INSERT INTO roles(name) VALUES ('BUYER'), ('SELLER'), ('ADMIN') ON CONFLICT (name) DO NOTHING;
INSERT INTO system_settings(id,store_name,support_email,support_phone,store_address,shipping_fee,free_shipping_threshold)
VALUES(1,'RiskMind','','','',25000,500000) ON CONFLICT (id) DO NOTHING;
INSERT INTO loyalty_rule_versions(name,status,config,effective_at,published_at)
SELECT 'Loyalty V1','PUBLISHED',
'{"spendPerPoint":10000,"expiryDays":365,"tierPeriodDays":365,"tiers":[{"code":"BRONZE","name":"Đồng","minimumSpend":0,"multiplierBps":10000},{"code":"SILVER","name":"Bạc","minimumSpend":2000000,"multiplierBps":11000},{"code":"GOLD","name":"Vàng","minimumSpend":10000000,"multiplierBps":12500},{"code":"PLATINUM","name":"Bạch kim","minimumSpend":30000000,"multiplierBps":15000}]}',
CURRENT_TIMESTAMP,CURRENT_TIMESTAMP
WHERE NOT EXISTS (SELECT 1 FROM loyalty_rule_versions WHERE status='PUBLISHED');
