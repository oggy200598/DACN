import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { api } from '../common/api';
import { useAuth } from '../accounts/authContext';
import CategorySection from './CategorySection';
import ProductSection from './ProductSection';

function HomePage() {
  const { user } = useAuth();
  const [products, setProducts] = useState([]);
  const [state, setState] = useState({ loading: true, error: null });
  const orderPath = user?.role === 'ADMIN' ? '/quan-tri/don-hang' : user?.role === 'SELLER' ? '/nguoi-ban/don-hang' : '/don-hang';
  const actions = [
    ['bi-grid', 'Sản phẩm', '/san-pham'],
    ['bi-shop', 'Cửa hàng', '/cua-hang'],
    ['bi-ticket-perforated', 'Mã giảm giá', '/ma-giam-gia'],
    ['bi-box-seam', 'Đơn hàng', orderPath],
    ...(!user || user.role === 'BUYER' ? [
      ['bi-gift', 'Khách hàng thân thiết', '/khach-hang-than-thiet'],
      ['bi-heart', 'Yêu thích', '/yeu-thich'],
    ] : [[user.role === 'ADMIN' ? 'bi-speedometer2' : 'bi-bar-chart', 'Quản lý', user.role === 'ADMIN' ? '/quan-tri' : '/nguoi-ban']]),
  ];

  useEffect(() => {
    let active = true;
    api.getProducts(36).then((data) => {
      if (active) {
        setProducts(Array.isArray(data) ? data : []);
        setState({ loading: false, error: null });
      }
    }).catch((error) => {
      if (active) setState({ loading: false, error: error.message || 'Không thể tải sản phẩm. Vui lòng thử lại sau.' });
    });
    return () => { active = false; };
  }, []);

  return (
    <div className="storefront-home">
      <div className="storefront-container">
        <nav className="storefront-shortcuts" aria-label="Mua sắm và tiện ích">
          {actions.map(([icon, label, to]) => (
            <Link key={to} to={to}><i className={`bi ${icon}`} aria-hidden="true" /><span>{label}</span></Link>
          ))}
        </nav>
        <CategorySection />
        <ProductSection products={products} loading={state.loading} error={state.error} />
      </div>
    </div>
  );
}

export default HomePage;
