import { useEffect, useState } from 'react';
import { api } from '../common/api';
import RiskAssessment from '../common/RiskAssessment';
import { valueLabel } from '../common/format';

const LEVEL_META = {
  LOW: { bg: '#d1fae5', color: '#059669', label: 'Thấp' },
  MEDIUM: { bg: '#fef3c7', color: '#b45309', label: 'Trung bình' },
  HIGH: { bg: '#fee2e2', color: '#dc2626', label: 'Cao' },
  CRITICAL: { bg: '#fecaca', color: '#991b1b', label: 'Rất cao' },
};

/** Admin Risk — thống kê risk toàn hệ thống. */
export default function AdminRiskPage() {
  const [overview, setOverview] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);
  const [query, setQuery] = useState('');
  const [orders, setOrders] = useState([]);
  const [selectedId, setSelectedId] = useState('');
  const [actionError, setActionError] = useState('');
  const [busy, setBusy] = useState('');
  const [searched, setSearched] = useState(false);
  const [assessment, setAssessment] = useState(null);
  const [scoredCode, setScoredCode] = useState('');

  useEffect(() => {
    let active = true;
    api
      .getRiskOverview()
      .then((data) => {
        if (active) setOverview(data);
      })
      .catch((err) => {
        if (active) setError(err instanceof Error ? err.message : 'Lỗi tải dữ liệu');
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, []);

  async function searchOrders(event) {
    event.preventDefault();
    if (busy) return;
    setBusy('search'); setActionError(''); setOrders([]); setSelectedId('');
    try {
      const result = await api.getAdminOrders(1, query.trim() ? { q: query.trim() } : {});
      setOrders(result.data ?? []); setSearched(true);
    } catch (err) { setActionError(err.message); }
    finally { setBusy(''); }
  }

  async function assess() {
    if (!selectedId || busy) return;
    setBusy('score'); setActionError('');
    try {
      const result = await api.scoreOrderRisk(selectedId);
      setAssessment(result.prediction);
      setScoredCode(orders.find((order) => String(order.id) === selectedId)?.order_code ?? '');
      api.getRiskOverview().then(setOverview).catch(() => {});
    } catch (err) { setActionError(err.message); }
    finally { setBusy(''); }
  }

  if (loading) return <div className="text-center text-muted py-5">Đang tải...</div>;
  if (error) return <div className="alert alert-danger py-2 small">{error}</div>;

  const levels = overview?.levels ?? {};

  return (
    <div>
      <h1 className="h5 fw-bold mb-3">Thống kê rủi ro</h1>

      <section className="bg-white rounded-3 border p-3 mb-4">
        <h2 className="h6 fw-bold">Đánh giá đơn hàng</h2>
        <form onSubmit={searchOrders} className="d-flex flex-wrap gap-2 mb-3">
          <label className="flex-grow-1">Tìm đơn hàng
            <input className="form-control mt-1" value={query} onChange={(event) => setQuery(event.target.value)} placeholder="Mã đơn, tên người nhận, số điện thoại hoặc email" maxLength={100} disabled={Boolean(busy)} />
          </label>
          <button className="btn btn-outline-secondary align-self-end" disabled={Boolean(busy)}>{busy === 'search' ? 'Đang tìm…' : 'Tìm kiếm'}</button>
        </form>
        {searched && orders.length === 0 && <p className="small text-muted">Không có đơn phù hợp.</p>}
        {orders.length > 0 && <div className="d-flex flex-wrap gap-2 align-items-end">
          <label className="flex-grow-1">Chọn đơn cần đánh giá
            <select className="form-select mt-1" value={selectedId} disabled={Boolean(busy)} onChange={(event) => setSelectedId(event.target.value)}>
              <option value="">Chọn một trong tối đa 20 đơn gần nhất</option>
              {orders.map((order) => <option key={String(order.id)} value={String(order.id)}>{order.order_code} · {order.shipping_receiver_name} · {valueLabel(order.status)}</option>)}
            </select>
          </label>
          <button type="button" className="btn btn-outline-secondary" disabled={!selectedId || Boolean(busy)} onClick={assess}>{busy === 'score' ? 'Đang đánh giá…' : 'Đánh giá'}</button>
        </div>}
        {actionError && <p role="alert" className="small text-danger mt-3 mb-0">{actionError} Kết quả cũ bên dưới chưa được thay thế.</p>}
      </section>

      <div className="row g-3 mb-4">
        {Object.entries(LEVEL_META).map(([key, meta]) => (
          <div key={key} className="col-6 col-md-3">
            <div
              className="rounded-3 border p-3"
              style={{ background: meta.bg, borderColor: '#e5e7eb' }}
            >
              <div className="fw-bold" style={{ color: meta.color, fontSize: 22 }}>
                {levels[key] ?? 0}
              </div>
              <small style={{ color: meta.color }}>{meta.label}</small>
            </div>
          </div>
        ))}
      </div>

      <div className="bg-white rounded-3 border p-3" style={{ borderColor: '#e5e7eb' }}>
        <h2 className="h6 fw-bold mb-2">Tổng quan</h2>
        <p className="small text-muted mb-0">
          Tổng số lượt chấm điểm: <strong>{overview?.totalScoredBuyers ?? 0}</strong>
        </p>
      </div>
      <div className="bg-white rounded-3 border p-3 mt-3">
        <h2 className="h6 fw-bold mb-3">{assessment ? `Kết quả đánh giá đơn ${scoredCode}` : 'Lần đánh giá gần nhất'}</h2>
        <RiskAssessment prediction={assessment ?? overview?.latest} />
      </div>
    </div>
  );
}
