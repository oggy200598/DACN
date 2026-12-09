import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../database/prisma.service';
import { serialize } from '../common/serialize';
import { BuyerFeaturesService } from './buyer-features.service';

export interface RiskAssessment {
  source: 'machine_learning';
  feature_contract: string;
  prediction: {
    buyer_id: string;
    order_id?: string | number | null;
    risk_level: string;
    risk_score: string | number;
    risk_probability: string | number;
  };
  recommendation: unknown;
}

@Injectable()
export class RiskScoringService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly features: BuyerFeaturesService,
  ) {}

  refreshFeatures(buyerId: string) {
    return this.features.refresh(buyerId);
  }

  async scoreBuyer(buyerId: string, orderId?: bigint) {
    const buyer = await this.prisma.users.findUnique({
      where: { id: buyerId },
      select: { id: true },
    });
    if (!buyer) throw new NotFoundException('Không tìm thấy người mua');
    if (
      orderId !== undefined &&
      !(await this.prisma.orders.findFirst({
        where: { id: orderId, buyer_id: buyerId },
        select: { id: true },
      }))
    ) {
      throw new BadRequestException('Đơn hàng không thuộc người mua');
    }
    const features = await this.features.refresh(buyerId, orderId);
    if (features.observed_outcomes < 5)
      throw new BadRequestException(
        `Chưa đủ cơ sở đánh giá: có ${features.observed_outcomes}/5 đơn đã có kết quả. Không xem khách ít lịch sử là rủi ro thấp.`,
      );
    const token = process.env.ML_SERVICE_TOKEN;
    if (token && token.length >= 32) {
      try {
        const response = await fetch(
          `${process.env.ML_SERVICE_URL ?? 'http://localhost:8000'}/predict/${buyerId}`,
          {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
              'X-Service-Token': token,
            },
            body: JSON.stringify({
              order_id: orderId?.toString() ?? null,
              as_of: features.assessed_at,
            }),
            signal: AbortSignal.timeout(3000),
          },
        );
        if (response.ok) {
          const result = (await response.json()) as RiskAssessment;
          if (
            result.source === 'machine_learning' &&
            result.feature_contract === 'buyer-events-v3-outcomes' &&
            result.prediction?.buyer_id === buyerId &&
            String(result.prediction.order_id ?? '') ===
              String(orderId ?? '') &&
            ['LOW', 'MEDIUM', 'HIGH', 'CRITICAL'].includes(
              result.prediction.risk_level,
            ) &&
            Number(result.prediction.risk_probability) >= 0 &&
            Number(result.prediction.risk_probability) <= 1
          )
            return result;
        }
      } catch {
        /* The explicitly identified rule model is available below. */
      }
    }
    const model = await this.prisma.ml_models.upsert({
      where: {
        model_name_version: { model_name: 'risk_heuristic', version: '3.0.0' },
      },
      update: {},
      create: {
        model_name: 'risk_heuristic',
        version: '3.0.0',
        algorithm: 'ObservedOutcomeRateWithWilsonInterval',
        is_active: false,
      },
    });
    // This is an observed adverse-outcome rate, not a fraud probability.
    // Pending orders cannot dilute the denominator. Velocity is context only.
    const probability = features.adverse_outcomes / features.observed_outcomes;
    const n = features.observed_outcomes;
    const z = 1.959963984540054;
    const denominator = 1 + (z * z) / n;
    const center = (probability + (z * z) / (2 * n)) / denominator;
    const radius =
      (z *
        Math.sqrt(
          (probability * (1 - probability)) / n + (z * z) / (4 * n * n),
        )) /
      denominator;
    const lower = Math.max(0, center - radius);
    const upper = Math.min(1, center + radius);
    const level =
      probability >= 0.8
        ? 'CRITICAL'
        : probability >= 0.5
          ? 'HIGH'
          : probability >= 0.25
            ? 'MEDIUM'
            : 'LOW';
    const score = Math.round(probability * 10000) / 100;
    const risky = level === 'HIGH' || level === 'CRITICAL';
    const prediction = await this.prisma.risk_predictions.create({
      data: {
        buyer_id: buyerId,
        order_id: orderId ?? null,
        model_id: model.id,
        risk_probability: probability,
        risk_score: score,
        risk_level: level,
        risk_explanations: {
          create: [
            'cancel_rate',
            'return_rate',
            'failure_rate',
            'non_receive_rate',
          ]
            .map((name) => ({
              feature_name: name,
              feature_value: features[name] as number,
              impact_value: 100 * (features[name] as number),
              impact_direction:
                (features[name] as number) > 0 ? 'POSITIVE' : 'NEUTRAL',
              description:
                'Điểm đóng góp từ tỷ lệ kết quả bất lợi trong các đơn đã có kết quả; chưa xác minh trách nhiệm của người mua, không kết luận gian lận.',
            }))
            .concat([
              {
                feature_name: 'observed_outcomes',
                feature_value: n,
                impact_value: 0,
                impact_direction: 'NEUTRAL',
                description: `Có ${n} đơn đã có kết quả trong ${features.total_orders} đơn lịch sử; tối thiểu 5 là điều kiện demo, chưa phải bảo đảm độ chính xác.`,
              },
              {
                feature_name: 'adverse_outcomes',
                feature_value: features.adverse_outcomes,
                impact_value: 0,
                impact_direction: 'NEUTRAL',
                description:
                  'Số đơn hủy, trả, giao thất bại hoặc không nhận; mỗi đơn chỉ tính một trạng thái tại thời điểm đánh giá.',
              },
              {
                feature_name: 'wilson_lower',
                feature_value: lower * 100,
                impact_value: 0,
                impact_direction: 'NEUTRAL',
                description:
                  'Cận dưới khoảng Wilson 95% của tỷ lệ lịch sử; giả định các kết quả là phép thử nhị phân độc lập, không phải độ chắc chắn của dự đoán.',
              },
              {
                feature_name: 'wilson_upper',
                feature_value: upper * 100,
                impact_value: 0,
                impact_direction: 'NEUTRAL',
                description:
                  'Cận trên khoảng Wilson 95%; không cộng vào điểm và không đại diện xác suất gian lận.',
              },
              {
                feature_name: 'orders_last_7_days',
                feature_value: features.orders_last_7_days,
                impact_value: 0,
                impact_direction: 'NEUTRAL',
                description:
                  'Tần suất chỉ để tham khảo, không tự tăng điểm vì mua thường xuyên.',
              },
            ]),
        },
        ...(risky
          ? {
              recommendations: {
                create: {
                  action_type: 'FLAG_FOR_REVIEW',
                  title: 'Kiểm tra lịch sử khách hàng trước khi xử lý đơn',
                  description: `Điểm lịch sử ${score}/100 từ ${features.adverse_outcomes}/${n} đơn có kết quả bất lợi. Khoảng Wilson 95%: ${(lower * 100).toFixed(1)}–${(upper * 100).toFixed(1)}%. Cần xác minh nguyên nhân; ngưỡng 25/50/80 là chính sách tạm, không tự hủy đơn hoặc khóa tài khoản.`,
                },
              },
            }
          : {}),
      },
      include: {
        risk_explanations: true,
        recommendations: true,
        ml_models: true,
      },
    });
    return serialize({
      source: 'historical_rules',
      feature_contract: 'buyer-events-v3-outcomes',
      assessed_at: features.assessed_at,
      evidence: {
        observed_outcomes: n,
        total_orders: features.total_orders,
        adverse_outcomes: features.adverse_outcomes,
        wilson95: [lower, upper],
        attribution: 'UNVERIFIED',
      },
      prediction,
      recommendation: prediction.recommendations[0] ?? null,
    });
  }
}
