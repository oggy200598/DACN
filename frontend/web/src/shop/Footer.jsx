import { Link } from 'react-router-dom';
import { useAuth } from '../accounts/authContext';

function Footer({ settings }) {
  const { user } = useAuth();
  const buyer = !user || user.role === 'BUYER';
  const portal = user?.role === 'ADMIN' ? '/quan-tri' : '/nguoi-ban';
  return (
    <footer className="storefront-footer">
      <div className="storefront-container">
        <div className="storefront-footer-grid">
          <section>
            <h2>{settings?.storeName || 'RiskMind'}</h2>
            <p>Tìm sản phẩm, mua sắm và theo dõi đơn hàng của bạn.</p>
            {settings?.storeAddress && <p>{settings.storeAddress}</p>}
            {settings?.supportEmail && <a href={`mailto:${settings.supportEmail}`}>{settings.supportEmail}</a>}
            {settings?.supportPhone && <a href={`tel:${settings.supportPhone.replace(/[^+0-9]/g, '')}`}>{settings.supportPhone}</a>}
          </section>
          <nav aria-label="Mua sắm">
            <h2>Mua sắm</h2>
            <Link to="/san-pham">Tất cả sản phẩm</Link>
            <Link to="/cua-hang">Danh sách cửa hàng</Link>
            <Link to="/ma-giam-gia">Mã giảm giá</Link>
            <Link to="/gio-vang">Giờ vàng giảm giá</Link>
          </nav>
          <nav aria-label="Tài khoản và đơn hàng">
            <h2>Tài khoản của bạn</h2>
            <Link to="/tai-khoan">Thông tin tài khoản</Link>
            <Link to={buyer ? '/don-hang' : `${portal}/don-hang`}>Đơn hàng</Link>
            {buyer && <Link to="/yeu-thich">Sản phẩm yêu thích</Link>}
            <Link to="/thong-bao">Thông báo</Link>
          </nav>
          <nav aria-label="Tiện ích">
            <h2>{buyer ? 'Khách hàng thân thiết' : 'Quản lý'}</h2>
            {buyer ? <>
              <Link to="/khach-hang-than-thiet">Điểm thưởng và hạng thành viên</Link>
              <Link to="/khach-hang-than-thiet?tab=rewards">Đổi điểm lấy ưu đãi</Link>
              <Link to="/khach-hang-than-thiet?tab=complaints">Gửi và theo dõi khiếu nại</Link>
              <Link to="/quen-mat-khau">Quên mật khẩu</Link>
            </> : <Link to={portal}>{user.role === 'ADMIN' ? 'Trang quản trị' : 'Kênh người bán'}</Link>}
          </nav>
        </div>
        <div className="storefront-copyright">© {new Date().getFullYear()} {settings?.storeName || 'RiskMind'}</div>
      </div>
    </footer>
  );
}

export default Footer;
