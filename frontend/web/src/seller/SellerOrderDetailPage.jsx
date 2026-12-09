import { valueLabel, formatCurrency, formatDateTime } from '../common/format';
import CodPaymentForm from '../common/CodPaymentForm';
import RiskAssessment from '../common/RiskAssessment';
import { useEffect, useState } from 'react';
import { Link, useParams } from 'react-router-dom';
import { api } from '../common/api';

/**
 * Seller Order Detail + Risk Assessment theo ORDER.
 * Backend: GET /orders/:id (ownership check) + GET /risk/orders/:orderId
 * (seller chỉ được xem risk của order thuộc shop mình — 403 nếu không).
 */
function SellerOrderDetailPage() {
  const { id } = useParams();
  const [order, setOrder] = useState(null);
  const [risk, setRisk] = useState(null);
  const [riskError, setRiskError] = useState(null);
  const [assessing, setAssessing] = useState(false);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);

  useEffect(() => {
    let active = true;

    async function load() {
      try {
        setLoading(true);
        setError(null);
        setRisk(null);
        setRiskError(null);
        const orderData = await api.getOrderById(id);
        if (!active) return;
        setOrder(orderData);

        try {
          const riskData = await api.getRiskForOrder(id);
          if (active) setRisk(riskData?.prediction ?? null);
        } catch (err) {
          if (active) setRiskError(err.message);
        }
      } catch (err) {
        if (active) {
          setError(err instanceof Error ? err.message : 'Không thể tải đơn hàng');
        }
      } finally {
        if (active) setLoading(false);
      }
    }

    load();
    return () => {
      active = false;
    };
  }, [id]);

  if (loading) {
    return <div className="text-center text-muted py-5">Đang tải...</div>;
  }

  if (error || !order) {
    return (
      <div className="text-center py-5">
        <i className="bi bi-receipt" style={{ fontSize: 56, color: '#ddd' }} />
        <h1 className="h5 mt-3">{error ?? 'Không tìm thấy đơn hàng'}</h1>
        <Link to="/nguoi-ban/don-hang" className="btn mt-3 text-white" style={{ background: 'var(--admin-accent)' }}>
          Về danh sách đơn hàng
        </Link>
      </div>
    );
  }

  async function assess() {
    setAssessing(true);
    setRiskError(null);
    try {
      const result = await api.scoreOrderRisk(id);
      setRisk(result.prediction);
    } catch (err) {
      setRiskError(err.message);
    } finally {
      setAssessing(false);
    }
  }

  return (
    <div>
      <CodPaymentForm order={order} onConfirmed={() => setOrder((previous) => ({ ...previous, payment_status: 'PAID' }))} />
      <div className="d-flex flex-wrap align-items-center gap-2 mb-3">
        <Link to="/nguoi-ban/don-hang" className="btn btn-sm btn-outline-secondary">
          <i className="bi bi-arrow-left me-1" />
          Đơn hàng
        </Link>
        <h1 className="mb-0">Đơn #{order.order_code}</h1>
      </div>

      <div className="row g-3">
        {/* Thông tin đơn */}
        <div className="col-lg-7">
          <div className="bg-white rounded-3 border p-3 mb-3" style={{ borderColor: '#e5e7eb' }}>
            <h2 className="h6 fw-bold mb-3">Thông tin đơn hàng</h2>
            <dl className="row small mb-0">
              <dt className="col-5 text-muted">Khách hàng</dt>
              <dd className="col-7">{order.shipping_receiver_name}</dd>
              <dt className="col-5 text-muted">Số điện thoại</dt>
              <dd className="col-7">{order.shipping_phone}</dd>
              <dt className="col-5 text-muted">Địa chỉ</dt>
              <dd className="col-7">{order.shipping_address_detail}</dd>
              <dt className="col-5 text-muted">Ngày đặt</dt>
              <dd className="col-7">{formatDateTime(order.created_at)}</dd>
              <dt className="col-5 text-muted">Trạng thái</dt>
              <dd className="col-7">{valueLabel(order.status)}</dd>
              <dt className="col-5 text-muted">Tổng tiền</dt>
              <dd className="col-7 fw-bold">{formatCurrency(Number(order.total_amount))}</dd>
            </dl>
          </div>

          <div className="bg-white rounded-3 border p-3" style={{ borderColor: '#e5e7eb' }}>
            <h2 className="h6 fw-bold mb-3">Sản phẩm</h2>
            {(order.order_items ?? []).map((item) => (
              <div key={String(item.id)} className="d-flex justify-content-between small border-bottom py-2">
                <span>
                  {item.product_name} × {item.quantity}
                </span>
                <span className="fw-semibold">{formatCurrency(Number(item.subtotal))}</span>
              </div>
            ))}
          </div>
        </div>

        {/* Risk Assessment */}
        <div className="col-lg-5">
          <div className="bg-white rounded-3 border p-3" style={{ borderColor: '#e5e7eb' }}>
            <h2 className="h6 fw-bold mb-3">
              <i className="bi bi-shield-exclamation me-1" style={{ color: '#dc2626' }} />
              Đánh giá rủi ro
            </h2>
            <button type="button" className="btn btn-sm btn-outline-secondary mb-3" disabled={assessing} onClick={assess}>
              {assessing ? 'Đang đánh giá…' : risk ? 'Đánh giá lại' : 'Đánh giá đơn hàng'}
            </button>
            {riskError && <p role="alert" className="small text-danger">{riskError}{risk && ' Kết quả bên dưới là lần đánh giá trước.'}</p>}
            <RiskAssessment prediction={risk} />
          </div>
        </div>
      </div>
    </div>
  );
}

export default SellerOrderDetailPage;
