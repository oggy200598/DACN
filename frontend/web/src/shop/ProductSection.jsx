import { Link } from 'react-router-dom';
import { formatCurrency, formatSold, getCouponLabel, getCouponTitle } from '../common/format';

function ProductSection({ products, loading, error }) {
  return (
    <section className="storefront-products" aria-labelledby="home-products-title">
      <div className="storefront-section-heading">
        <h1 id="home-products-title">Khám phá sản phẩm</h1>
        <Link to="/san-pham">Xem tất cả <i className="bi bi-arrow-right" aria-hidden="true" /></Link>
      </div>
      {loading ? <p className="storefront-state" role="status">Đang tải sản phẩm...</p>
        : error ? <p className="storefront-state text-danger" role="alert">{error}</p>
        : !products?.length ? <p className="storefront-state">Chưa có sản phẩm.</p>
        : <div className="storefront-product-grid">
          {products.map((product) => {
            const image = product.images?.find((item) => item.isPrimary)?.imageUrl ?? product.images?.[0]?.imageUrl;
            const sold = Number(product.soldQuantity ?? 0);
            return (
              <Link to={`/san-pham/${product.id}`} className="storefront-product-card" key={product.id}>
                <div className="storefront-product-image">
                  {image ? <img src={image} alt={product.name} loading="lazy" /> : <span>Chưa có ảnh</span>}
                  {Number(product.discountPercent) > 0 && <span className="storefront-discount">−{product.discountPercent}%</span>}
                </div>
                <div className="storefront-product-info">
                  <h2 title={product.name}>{product.name}</h2>
                  {product.shop?.name && <p className="storefront-product-shop">{product.shop.name}</p>}
                  <div className="storefront-product-price">{formatCurrency(product.price)}</div>
                  <div className="storefront-product-meta">
                    {sold > 0 && <span>Đã bán {formatSold(sold)}</span>}
                    {(product.coupons ?? []).slice(0, 1).map((coupon) => <span className="storefront-product-coupon" key={coupon.id} title={getCouponTitle(coupon)}>{getCouponLabel(coupon)}</span>)}
                  </div>
                </div>
              </Link>
            );
          })}
        </div>}
      {!loading && !error && products?.length > 0 && <div className="storefront-more"><Link to="/san-pham">Xem thêm sản phẩm <i className="bi bi-arrow-right" aria-hidden="true" /></Link></div>}
    </section>
  );
}

export default ProductSection;
