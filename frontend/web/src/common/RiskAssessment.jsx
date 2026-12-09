import { formatDateTime, valueLabel } from './format';

const LABELS = {
  cancel_rate: 'Tỷ lệ đơn hủy', return_rate: 'Tỷ lệ trả hàng',
  failure_rate: 'Tỷ lệ giao thất bại', non_receive_rate: 'Tỷ lệ không nhận hàng',
  total_order_value: 'Giá trị đơn đã giao và thanh toán', average_order_value: 'Giá trị đơn trung bình',
  orders_last_7_days: 'Đơn trong 7 ngày', orders_last_30_days: 'Đơn trong 30 ngày',
  avg_order_interval: 'Khoảng cách đặt đơn trung bình (ngày)',
  decision_threshold: 'Ngưỡng đưa vào rà soát',
};

export default function RiskAssessment({ prediction }) {
  if (!prediction) return <p className="small text-muted mb-0">Chưa có đánh giá. Khách cần ít nhất 5 đơn lịch sử đã có kết quả; ít dữ liệu không đồng nghĩa rủi ro thấp.</p>;
  const model = prediction.ml_models ?? prediction.model;
  const modelName = model?.model_name ?? model?.name ?? '';
  const rules = modelName === 'risk_heuristic';
  const currentRules = rules && model?.version === '3.0.0';
  const explanations = (prediction.risk_explanations ?? prediction.explanations ?? []).map((item) => ({
    name: item.feature_name ?? item.featureName,
    value: Number(item.feature_value ?? item.featureValue),
    description: item.description,
  }));
  const evidence = (name) => explanations.find((item) => item.name === name)?.value;
  const lower = evidence('wilson_lower'), upper = evidence('wilson_upper');
  const observed = evidence('observed_outcomes'), adverse = evidence('adverse_outcomes');
  const level = prediction.risk_level ?? prediction.riskLevel;
  const score = Number(prediction.risk_score ?? prediction.riskScore);

  return <div>
    <div className="d-flex justify-content-between gap-3 border-bottom pb-3 mb-3">
      <div><div className="small text-muted">Mức rà soát</div><strong>{valueLabel(level)}</strong></div>
      <div className="text-end"><div className="small text-muted">Điểm / 100</div><strong className="fs-4">{score.toFixed(1)}</strong></div>
    </div>
    <p className="small mb-1">Nguồn: <strong>{rules ? 'Quy tắc lịch sử' : modelName ? 'Mô hình học máy' : 'Chưa xác định'}</strong>{model?.version ? ` · ${model.version}` : ''}</p>
    <p className="small text-muted">Cập nhật: {formatDateTime(prediction.predicted_at ?? prediction.predictedAt)}</p>
    {observed !== undefined && <p className="small">Căn cứ: <strong>{adverse}/{observed}</strong> đơn có kết quả bất lợi.</p>}
    {lower !== undefined && upper !== undefined && <p className="small">Khoảng Wilson 95% của tỷ lệ lịch sử: <strong>{lower.toFixed(1)}–{upper.toFixed(1)}%</strong>. Khoảng rộng cho thấy dữ liệu còn ít; không phải độ chắc chắn của dự đoán.</p>}
    <dl className="small mb-2">
      {explanations.filter((item) => LABELS[item.name]).map((item) => <div key={item.name} className="d-flex justify-content-between gap-3 border-bottom py-2">
        <dt className="fw-normal" title={item.description}>{LABELS[item.name]}</dt>
        <dd className="mb-0 text-nowrap">{item.name.endsWith('_rate') || item.name === 'decision_threshold' ? `${(item.value * 100).toFixed(1)}%` : item.value.toLocaleString('vi-VN', { maximumFractionDigits: 2 })}</dd>
      </div>)}
    </dl>
    <p className="small text-muted mb-0">{currentRules
      ? 'Điểm là tỷ lệ kết quả bất lợi trong các đơn đã có kết quả, không phải xác suất gian lận. Chưa xác minh trách nhiệm của người mua. Tần suất không tự tăng điểm; ngưỡng phân loại là chính sách tạm.'
      : rules ? 'Kết quả được tạo bằng công thức quy tắc phiên bản cũ. Đánh giá lại để sử dụng công thức hiện tại và xem căn cứ. Điểm cũ không phải xác suất gian lận.'
      : modelName ? 'Mô hình chỉ phục vụ thử nghiệm nội bộ khi đạt điều kiện đánh giá. Đầu ra chưa được xác nhận là xác suất đã hiệu chỉnh trên giao dịch thực tế.'
      : 'Chưa xác định được nguồn kết quả. Cần kiểm tra phiên bản hoặc đánh giá lại trước khi sử dụng.'}</p>
    <p className="small text-muted mt-2 mb-0">Cần xem xét nguyên nhân trước khi quyết định. Chấm điểm không tự hủy đơn hoặc khóa tài khoản.</p>
  </div>;
}
