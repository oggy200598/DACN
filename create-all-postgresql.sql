-- PostgreSQL 17. Create an empty database in pgAdmin 4, then run this file in Query Tool.

-- This file contains schema and public default policy only; no private customer records.

BEGIN;

-- CreateSchema
CREATE SCHEMA IF NOT EXISTS "public";

-- CreateTable
CREATE TABLE "addresses" (
    "version" INTEGER NOT NULL DEFAULT 1,
    "id" BIGSERIAL NOT NULL,
    "user_id" UUID NOT NULL,
    "receiver_name" VARCHAR(255) NOT NULL,
    "phone" VARCHAR(20) NOT NULL,
    "province" VARCHAR(100) NOT NULL,
    "district" VARCHAR(100) NOT NULL,
    "ward" VARCHAR(100) NOT NULL,
    "address_detail" TEXT NOT NULL,
    "is_default" BOOLEAN NOT NULL DEFAULT false,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "addresses_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "system_settings" (
    "id" INTEGER NOT NULL,
    "store_name" VARCHAR(150) NOT NULL,
    "support_email" VARCHAR(255) NOT NULL,
    "support_phone" VARCHAR(20) NOT NULL,
    "store_address" VARCHAR(500) NOT NULL,
    "shipping_fee" DECIMAL(15,2) NOT NULL,
    "free_shipping_threshold" DECIMAL(15,2) NOT NULL,
    "version" INTEGER NOT NULL DEFAULT 1,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "system_settings_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "audit_logs" (
    "id" BIGSERIAL NOT NULL,
    "user_id" UUID,
    "action" VARCHAR(100) NOT NULL,
    "entity_type" VARCHAR(100) NOT NULL,
    "entity_id" BIGINT,
    "old_data" TEXT,
    "new_data" TEXT,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "audit_logs_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "buyer_features" (
    "id" BIGSERIAL NOT NULL,
    "buyer_id" UUID NOT NULL,
    "feature_date" DATE NOT NULL,
    "cancel_rate" DECIMAL(8,5) NOT NULL DEFAULT 0,
    "return_rate" DECIMAL(8,5) NOT NULL DEFAULT 0,
    "failure_rate" DECIMAL(8,5) NOT NULL DEFAULT 0,
    "non_receive_rate" DECIMAL(8,5) NOT NULL DEFAULT 0,
    "total_order_value" DECIMAL(15,2) NOT NULL DEFAULT 0,
    "average_order_value" DECIMAL(15,2) NOT NULL DEFAULT 0,
    "orders_last_7_days" INTEGER NOT NULL DEFAULT 0,
    "orders_last_30_days" INTEGER NOT NULL DEFAULT 0,
    "avg_order_interval" DECIMAL(10,2) NOT NULL DEFAULT 0,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "buyer_features_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "buyer_profiles" (
    "id" BIGSERIAL NOT NULL,
    "buyer_id" UUID NOT NULL,
    "total_orders" INTEGER NOT NULL DEFAULT 0,
    "completed_orders" INTEGER NOT NULL DEFAULT 0,
    "cancelled_orders" INTEGER NOT NULL DEFAULT 0,
    "returned_orders" INTEGER NOT NULL DEFAULT 0,
    "failed_orders" INTEGER NOT NULL DEFAULT 0,
    "non_received_orders" INTEGER NOT NULL DEFAULT 0,
    "total_spent" DECIMAL(15,2) NOT NULL DEFAULT 0,
    "average_order_value" DECIMAL(15,2) NOT NULL DEFAULT 0,
    "first_order_at" TIMESTAMPTZ(3),
    "last_order_at" TIMESTAMPTZ(3),
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "buyer_profiles_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "cart_items" (
    "id" BIGSERIAL NOT NULL,
    "cart_id" BIGINT NOT NULL,
    "product_id" BIGINT NOT NULL,
    "variant_id" BIGINT,
    "quantity" INTEGER NOT NULL DEFAULT 1,
    "price" DECIMAL(15,2) NOT NULL,

    CONSTRAINT "cart_items_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "carts" (
    "id" BIGSERIAL NOT NULL,
    "user_id" UUID NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "carts_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "categories" (
    "id" BIGSERIAL NOT NULL,
    "parent_id" BIGINT,
    "name" VARCHAR(255) NOT NULL,
    "description" TEXT,
    "status" VARCHAR(40) NOT NULL DEFAULT 'ACTIVE',

    CONSTRAINT "categories_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "coupon_categories" (
    "coupon_id" BIGINT NOT NULL,
    "category_id" BIGINT NOT NULL,

    CONSTRAINT "coupon_categories_pkey" PRIMARY KEY ("coupon_id","category_id")
);

-- CreateTable
CREATE TABLE "coupons" (
    "id" BIGSERIAL NOT NULL,
    "code" VARCHAR(50) NOT NULL,
    "name" VARCHAR(255) NOT NULL,
    "discount_type" VARCHAR(40) NOT NULL,
    "discount_value" DECIMAL(15,2) NOT NULL DEFAULT 0,
    "min_order_value" DECIMAL(15,2) NOT NULL DEFAULT 0,
    "max_discount" DECIMAL(15,2),
    "usage_limit" INTEGER,
    "used_count" INTEGER NOT NULL DEFAULT 0,
    "start_at" TIMESTAMPTZ(3) NOT NULL,
    "end_at" TIMESTAMPTZ(3) NOT NULL,
    "status" VARCHAR(40) NOT NULL DEFAULT 'ACTIVE',
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "loyalty_owner_id" UUID,

    CONSTRAINT "coupons_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "ml_models" (
    "id" BIGSERIAL NOT NULL,
    "model_name" VARCHAR(100) NOT NULL,
    "algorithm" VARCHAR(100) NOT NULL,
    "version" VARCHAR(50) NOT NULL,
    "accuracy" DECIMAL(8,5),
    "precision_score" DECIMAL(8,5),
    "recall_score" DECIMAL(8,5),
    "f1_score" DECIMAL(8,5),
    "roc_auc" DECIMAL(8,5),
    "model_path" TEXT,
    "is_active" BOOLEAN NOT NULL DEFAULT false,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "ml_models_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "ml_training_runs" (
    "id" BIGSERIAL NOT NULL,
    "model_id" BIGINT NOT NULL,
    "dataset_version" VARCHAR(100),
    "feature_date_from" DATE,
    "feature_date_to" DATE,
    "training_samples" INTEGER,
    "testing_samples" INTEGER,
    "started_at" TIMESTAMPTZ(3),
    "completed_at" TIMESTAMPTZ(3),
    "status" VARCHAR(40) NOT NULL DEFAULT 'RUNNING',

    CONSTRAINT "ml_training_runs_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "notifications" (
    "id" BIGSERIAL NOT NULL,
    "user_id" UUID NOT NULL,
    "title" VARCHAR(255) NOT NULL,
    "message" TEXT NOT NULL,
    "type" VARCHAR(40) NOT NULL,
    "reference_type" VARCHAR(50),
    "reference_id" BIGINT,
    "is_read" BOOLEAN NOT NULL DEFAULT false,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "notifications_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "order_items" (
    "id" BIGSERIAL NOT NULL,
    "order_id" BIGINT NOT NULL,
    "product_id" BIGINT NOT NULL,
    "variant_id" BIGINT,
    "product_name" VARCHAR(255) NOT NULL,
    "quantity" INTEGER NOT NULL,
    "unit_price" DECIMAL(15,2) NOT NULL,
    "subtotal" DECIMAL(15,2) NOT NULL,

    CONSTRAINT "order_items_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "order_status_history" (
    "id" BIGSERIAL NOT NULL,
    "order_id" BIGINT NOT NULL,
    "old_status" VARCHAR(40),
    "new_status" VARCHAR(40) NOT NULL,
    "changed_by" UUID,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "order_status_history_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "orders" (
    "id" BIGSERIAL NOT NULL,
    "order_code" VARCHAR(50) NOT NULL,
    "buyer_id" UUID NOT NULL,
    "shop_id" BIGINT NOT NULL,
    "shipping_address_id" BIGINT,
    "shipping_receiver_name" VARCHAR(255) NOT NULL,
    "shipping_phone" VARCHAR(20) NOT NULL,
    "shipping_province" VARCHAR(100) NOT NULL,
    "shipping_district" VARCHAR(100) NOT NULL,
    "shipping_ward" VARCHAR(100) NOT NULL,
    "shipping_address_detail" TEXT NOT NULL,
    "note" TEXT,
    "inventory_reserved" BOOLEAN NOT NULL DEFAULT false,
    "subtotal" DECIMAL(15,2) NOT NULL,
    "shipping_fee" DECIMAL(15,2) NOT NULL DEFAULT 0,
    "discount_amount" DECIMAL(15,2) NOT NULL DEFAULT 0,
    "total_amount" DECIMAL(15,2) NOT NULL,
    "status" VARCHAR(40) NOT NULL DEFAULT 'PENDING',
    "payment_status" VARCHAR(40) NOT NULL DEFAULT 'UNPAID',
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "orders_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "payments" (
    "id" BIGSERIAL NOT NULL,
    "order_id" BIGINT NOT NULL,
    "method" VARCHAR(40) NOT NULL,
    "amount" DECIMAL(15,2) NOT NULL,
    "status" VARCHAR(40) NOT NULL DEFAULT 'UNPAID',
    "transaction_code" VARCHAR(100),
    "paid_at" TIMESTAMPTZ(3),

    CONSTRAINT "payments_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "product_images" (
    "id" BIGSERIAL NOT NULL,
    "product_id" BIGINT NOT NULL,
    "image_url" TEXT NOT NULL,
    "is_primary" BOOLEAN NOT NULL DEFAULT false,

    CONSTRAINT "product_images_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "product_variants" (
    "id" BIGSERIAL NOT NULL,
    "product_id" BIGINT NOT NULL,
    "variant_name" VARCHAR(255) NOT NULL,
    "price" DECIMAL(15,2) NOT NULL,
    "stock_quantity" INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT "product_variants_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "products" (
    "id" BIGSERIAL NOT NULL,
    "shop_id" BIGINT NOT NULL,
    "category_id" BIGINT,
    "name" VARCHAR(255) NOT NULL,
    "description" TEXT,
    "price" DECIMAL(15,2) NOT NULL,
    "stock_quantity" INTEGER NOT NULL DEFAULT 0,
    "status" VARCHAR(40) NOT NULL DEFAULT 'ACTIVE',
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "products_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "recommendation_actions" (
    "id" BIGSERIAL NOT NULL,
    "recommendation_id" BIGINT NOT NULL,
    "seller_id" UUID NOT NULL,
    "decision" VARCHAR(40) NOT NULL,
    "note" TEXT,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "recommendation_actions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "recommendations" (
    "id" BIGSERIAL NOT NULL,
    "prediction_id" BIGINT NOT NULL,
    "action_type" VARCHAR(40) NOT NULL,
    "title" VARCHAR(255) NOT NULL,
    "description" TEXT,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "recommendations_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "returns" (
    "id" BIGSERIAL NOT NULL,
    "order_id" BIGINT NOT NULL,
    "reason" TEXT NOT NULL,
    "status" VARCHAR(40) NOT NULL DEFAULT 'REQUESTED',
    "requested_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "processed_at" TIMESTAMPTZ(3),

    CONSTRAINT "returns_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "reviews" (
    "id" BIGSERIAL NOT NULL,
    "order_id" BIGINT NOT NULL,
    "product_id" BIGINT NOT NULL,
    "buyer_id" UUID NOT NULL,
    "rating" INTEGER NOT NULL,
    "comment" TEXT,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "reviews_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "risk_explanations" (
    "id" BIGSERIAL NOT NULL,
    "prediction_id" BIGINT NOT NULL,
    "feature_name" VARCHAR(100) NOT NULL,
    "feature_value" DECIMAL(15,5),
    "impact_value" DECIMAL(15,5),
    "impact_direction" VARCHAR(40),
    "description" TEXT,

    CONSTRAINT "risk_explanations_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "risk_predictions" (
    "id" BIGSERIAL NOT NULL,
    "buyer_id" UUID NOT NULL,
    "order_id" BIGINT,
    "model_id" BIGINT NOT NULL,
    "risk_probability" DECIMAL(8,5) NOT NULL,
    "risk_score" DECIMAL(5,2) NOT NULL,
    "risk_level" VARCHAR(40) NOT NULL,
    "predicted_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "risk_predictions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "roles" (
    "id" BIGSERIAL NOT NULL,
    "name" VARCHAR(50) NOT NULL,

    CONSTRAINT "roles_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "shipments" (
    "id" BIGSERIAL NOT NULL,
    "order_id" BIGINT NOT NULL,
    "carrier" VARCHAR(100) NOT NULL,
    "tracking_code" VARCHAR(100),
    "status" VARCHAR(40) NOT NULL DEFAULT 'PENDING',
    "shipped_at" TIMESTAMPTZ(3),
    "delivered_at" TIMESTAMPTZ(3),

    CONSTRAINT "shipments_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "shop_members" (
    "shop_id" BIGINT NOT NULL,
    "user_id" UUID NOT NULL,
    "role" VARCHAR(50) NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "shop_members_pkey" PRIMARY KEY ("shop_id","user_id")
);

-- CreateTable
CREATE TABLE "shops" (
    "id" BIGSERIAL NOT NULL,
    "owner_id" UUID NOT NULL,
    "name" VARCHAR(255) NOT NULL,
    "description" TEXT,
    "logo_url" TEXT,
    "status" VARCHAR(40) NOT NULL DEFAULT 'ACTIVE',
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "shops_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "user_roles" (
    "user_id" UUID NOT NULL,
    "role_id" BIGINT NOT NULL,

    CONSTRAINT "user_roles_pkey" PRIMARY KEY ("user_id","role_id")
);

-- CreateTable
CREATE TABLE "users" (
    "auth_version" INTEGER NOT NULL DEFAULT 0,
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "email" VARCHAR(255) NOT NULL,
    "password_hash" VARCHAR(255) NOT NULL,
    "token_version" INTEGER NOT NULL DEFAULT 0,
    "full_name" VARCHAR(255),
    "phone" VARCHAR(20),
    "avatar_url" TEXT,
    "status" VARCHAR(40) NOT NULL DEFAULT 'ACTIVE',
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "users_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "password_reset_tokens" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "token_hash" VARCHAR(64) NOT NULL,
    "expires_at" TIMESTAMPTZ(3) NOT NULL,
    "used_at" TIMESTAMPTZ(3),
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "mail_payload" TEXT,
    "mail_state" VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    "mail_attempts" INTEGER NOT NULL DEFAULT 0,
    "mail_next_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "mail_lease_at" TIMESTAMPTZ(3),

    CONSTRAINT "password_reset_tokens_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "loyalty_members" (
    "user_id" UUID NOT NULL,
    "balance" INTEGER NOT NULL DEFAULT 0,
    "qualifying_spend" DECIMAL(15,2) NOT NULL DEFAULT 0,
    "tier_code" VARCHAR(30) NOT NULL DEFAULT 'BRONZE',
    "cycle_started_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "joined_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "loyalty_members_pkey" PRIMARY KEY ("user_id")
);

-- CreateTable
CREATE TABLE "loyalty_rule_versions" (
    "id" BIGSERIAL NOT NULL,
    "name" VARCHAR(150) NOT NULL,
    "status" VARCHAR(20) NOT NULL DEFAULT 'DRAFT',
    "config" TEXT NOT NULL,
    "effective_at" TIMESTAMPTZ(3),
    "created_by" UUID,
    "published_by" UUID,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "published_at" TIMESTAMPTZ(3),

    CONSTRAINT "loyalty_rule_versions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "loyalty_point_transactions" (
    "id" BIGSERIAL NOT NULL,
    "member_id" UUID NOT NULL,
    "kind" VARCHAR(20) NOT NULL,
    "points" INTEGER NOT NULL,
    "qualifying_amount" DECIMAL(15,2) NOT NULL DEFAULT 0,
    "source_key" VARCHAR(150) NOT NULL,
    "order_id" BIGINT,
    "rule_version_id" BIGINT,
    "description" VARCHAR(500) NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "loyalty_point_transactions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "loyalty_point_lots" (
    "id" BIGSERIAL NOT NULL,
    "transaction_id" BIGINT NOT NULL,
    "member_id" UUID NOT NULL,
    "remaining" INTEGER NOT NULL,
    "expires_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "loyalty_point_lots_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "loyalty_rewards" (
    "id" BIGSERIAL NOT NULL,
    "name" VARCHAR(150) NOT NULL,
    "description" TEXT,
    "points_cost" INTEGER NOT NULL,
    "discount_value" DECIMAL(15,2) NOT NULL,
    "min_order_value" DECIMAL(15,2) NOT NULL DEFAULT 0,
    "minimum_tier_spend" DECIMAL(15,2) NOT NULL DEFAULT 0,
    "stock" INTEGER NOT NULL,
    "voucher_days" INTEGER NOT NULL,
    "active" BOOLEAN NOT NULL DEFAULT true,
    "created_by" UUID NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "loyalty_rewards_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "loyalty_redemptions" (
    "id" BIGSERIAL NOT NULL,
    "member_id" UUID NOT NULL,
    "reward_id" BIGINT NOT NULL,
    "coupon_id" BIGINT NOT NULL,
    "coupon_code" VARCHAR(50) NOT NULL,
    "points_spent" INTEGER NOT NULL,
    "request_key" UUID NOT NULL,
    "expires_at" TIMESTAMPTZ(3) NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "loyalty_redemptions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "loyalty_complaints" (
    "id" BIGSERIAL NOT NULL,
    "member_id" UUID NOT NULL,
    "order_id" BIGINT,
    "type" VARCHAR(30) NOT NULL,
    "message" TEXT NOT NULL,
    "status" VARCHAR(20) NOT NULL DEFAULT 'OPEN',
    "response" TEXT,
    "handled_by" UUID,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "loyalty_complaints_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "loyalty_adjustments" (
    "id" BIGSERIAL NOT NULL,
    "request_key" UUID,
    "member_id" UUID NOT NULL,
    "complaint_id" BIGINT,
    "points" INTEGER NOT NULL,
    "reason" TEXT NOT NULL,
    "status" VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    "requested_by" UUID NOT NULL,
    "decided_by" UUID,
    "decision_note" TEXT,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "decided_at" TIMESTAMPTZ(3),

    CONSTRAINT "loyalty_adjustments_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "wishlist_items" (
    "wishlist_id" BIGINT NOT NULL,
    "product_id" BIGINT NOT NULL,

    CONSTRAINT "wishlist_items_pkey" PRIMARY KEY ("wishlist_id","product_id")
);

-- CreateTable
CREATE TABLE "wishlists" (
    "id" BIGSERIAL NOT NULL,
    "user_id" UUID NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "wishlists_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "payment_attempts" (
    "id" VARCHAR(32) NOT NULL,
    "provider" VARCHAR(20) NOT NULL DEFAULT 'VNPAY',
    "payment_url" TEXT,
    "order_id" BIGINT NOT NULL,
    "amount" DECIMAL(15,2) NOT NULL,
    "status" VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    "provider_transaction" VARCHAR(100),
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "expires_at" TIMESTAMPTZ(3) NOT NULL,
    "paid_at" TIMESTAMPTZ(3),

    CONSTRAINT "payment_attempts_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "checkout_requests" (
    "buyer_id" UUID NOT NULL,
    "idempotency_key" VARCHAR(64) NOT NULL,
    "request_hash" VARCHAR(64) NOT NULL,
    "response" TEXT NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "checkout_requests_pkey" PRIMARY KEY ("buyer_id","idempotency_key")
);

-- CreateTable
CREATE TABLE "coupon_redemptions" (
    "order_id" BIGINT NOT NULL,
    "coupon_id" BIGINT NOT NULL,
    "buyer_id" UUID NOT NULL,
    "coupon_code" VARCHAR(50) NOT NULL,
    "discount_amount" DECIMAL(15,2) NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "coupon_redemptions_pkey" PRIMARY KEY ("order_id")
);

-- CreateIndex
CREATE INDEX "idx_addresses_user_id" ON "addresses"("user_id");

-- CreateIndex
CREATE INDEX "idx_audit_logs_entity" ON "audit_logs"("entity_type", "entity_id");

-- CreateIndex
CREATE INDEX "idx_audit_logs_user_id" ON "audit_logs"("user_id");

-- CreateIndex
CREATE INDEX "idx_buyer_features_buyer_date" ON "buyer_features"("buyer_id", "feature_date" DESC);

-- CreateIndex
CREATE UNIQUE INDEX "buyer_features_buyer_id_feature_date_key" ON "buyer_features"("buyer_id", "feature_date");

-- CreateIndex
CREATE UNIQUE INDEX "buyer_profiles_buyer_id_key" ON "buyer_profiles"("buyer_id");

-- CreateIndex
CREATE INDEX "idx_cart_items_cart_id" ON "cart_items"("cart_id");

-- CreateIndex
CREATE INDEX "idx_cart_items_product_id" ON "cart_items"("product_id");

-- CreateIndex
CREATE UNIQUE INDEX "uq_cart_variant" ON "cart_items"("cart_id", "product_id", "variant_id");

-- CreateIndex
CREATE UNIQUE INDEX "uq_carts_user_id" ON "carts"("user_id");

-- CreateIndex
CREATE INDEX "idx_categories_parent_id" ON "categories"("parent_id");

-- CreateIndex
CREATE INDEX "idx_coupon_categories_category" ON "coupon_categories"("category_id");

-- CreateIndex
CREATE UNIQUE INDEX "coupons_code_key" ON "coupons"("code");

-- CreateIndex
CREATE INDEX "idx_coupons_status_time" ON "coupons"("status", "start_at", "end_at");

-- CreateIndex
CREATE UNIQUE INDEX "ml_models_model_name_version_key" ON "ml_models"("model_name", "version");

-- CreateIndex
CREATE INDEX "idx_ml_training_runs_model_id" ON "ml_training_runs"("model_id");

-- CreateIndex
CREATE INDEX "idx_notifications_reference" ON "notifications"("reference_type", "reference_id");

-- CreateIndex
CREATE INDEX "idx_notifications_user_unread" ON "notifications"("user_id", "created_at" DESC);

-- CreateIndex
CREATE INDEX "idx_order_items_order_id" ON "order_items"("order_id");

-- CreateIndex
CREATE INDEX "idx_order_items_product_id" ON "order_items"("product_id");

-- CreateIndex
CREATE INDEX "idx_order_status_history_order_id" ON "order_status_history"("order_id");

-- CreateIndex
CREATE UNIQUE INDEX "orders_order_code_key" ON "orders"("order_code");

-- CreateIndex
CREATE INDEX "idx_orders_buyer_created" ON "orders"("buyer_id", "created_at" DESC);

-- CreateIndex
CREATE INDEX "idx_orders_buyer_id" ON "orders"("buyer_id");

-- CreateIndex
CREATE INDEX "idx_orders_shop_id" ON "orders"("shop_id");

-- CreateIndex
CREATE INDEX "idx_orders_status" ON "orders"("status");

-- CreateIndex
CREATE INDEX "idx_payments_order_id" ON "payments"("order_id");

-- CreateIndex
CREATE INDEX "idx_product_images_product_id" ON "product_images"("product_id");

-- CreateIndex
CREATE INDEX "idx_product_variants_product_id" ON "product_variants"("product_id");

-- CreateIndex
CREATE INDEX "idx_products_category_id" ON "products"("category_id");

-- CreateIndex
CREATE INDEX "idx_products_shop_id" ON "products"("shop_id");

-- CreateIndex
CREATE INDEX "idx_recommendation_actions_rec_id" ON "recommendation_actions"("recommendation_id");

-- CreateIndex
CREATE INDEX "idx_recommendations_prediction_id" ON "recommendations"("prediction_id");

-- CreateIndex
CREATE INDEX "idx_returns_order_id" ON "returns"("order_id");

-- CreateIndex
CREATE INDEX "idx_reviews_buyer_id" ON "reviews"("buyer_id");

-- CreateIndex
CREATE INDEX "idx_reviews_product_id" ON "reviews"("product_id");

-- CreateIndex
CREATE UNIQUE INDEX "reviews_order_id_product_id_buyer_id_key" ON "reviews"("order_id", "product_id", "buyer_id");

-- CreateIndex
CREATE INDEX "idx_risk_explanations_prediction_id" ON "risk_explanations"("prediction_id");

-- CreateIndex
CREATE INDEX "idx_risk_predictions_buyer_time" ON "risk_predictions"("buyer_id", "predicted_at" DESC);

-- CreateIndex
CREATE INDEX "idx_risk_predictions_order_id" ON "risk_predictions"("order_id");

-- CreateIndex
CREATE UNIQUE INDEX "roles_name_key" ON "roles"("name");

-- CreateIndex
CREATE INDEX "idx_shipments_order_id" ON "shipments"("order_id");

-- CreateIndex
CREATE INDEX "idx_shop_members_user_id" ON "shop_members"("user_id");

-- CreateIndex
CREATE INDEX "idx_shops_owner_id" ON "shops"("owner_id");

-- CreateIndex
CREATE UNIQUE INDEX "users_email_key" ON "users"("email");

-- CreateIndex
CREATE UNIQUE INDEX "password_reset_tokens_token_hash_key" ON "password_reset_tokens"("token_hash");

-- CreateIndex
CREATE INDEX "password_reset_tokens_user_id_created_at_idx" ON "password_reset_tokens"("user_id", "created_at");

-- CreateIndex
CREATE INDEX "password_reset_tokens_mail_state_mail_next_at_idx" ON "password_reset_tokens"("mail_state", "mail_next_at");

-- CreateIndex
CREATE UNIQUE INDEX "loyalty_rule_versions_effective_at_key" ON "loyalty_rule_versions"("effective_at");

-- CreateIndex
CREATE INDEX "loyalty_rule_versions_status_effective_at_idx" ON "loyalty_rule_versions"("status", "effective_at");

-- CreateIndex
CREATE UNIQUE INDEX "loyalty_point_transactions_source_key_key" ON "loyalty_point_transactions"("source_key");

-- CreateIndex
CREATE INDEX "loyalty_point_transactions_member_id_created_at_id_idx" ON "loyalty_point_transactions"("member_id", "created_at" DESC, "id" DESC);

-- CreateIndex
CREATE INDEX "loyalty_point_transactions_order_id_idx" ON "loyalty_point_transactions"("order_id");

-- CreateIndex
CREATE UNIQUE INDEX "loyalty_point_lots_transaction_id_key" ON "loyalty_point_lots"("transaction_id");

-- CreateIndex
CREATE INDEX "loyalty_point_lots_member_id_expires_at_idx" ON "loyalty_point_lots"("member_id", "expires_at");

-- CreateIndex
CREATE UNIQUE INDEX "loyalty_redemptions_coupon_id_key" ON "loyalty_redemptions"("coupon_id");

-- CreateIndex
CREATE UNIQUE INDEX "loyalty_redemptions_coupon_code_key" ON "loyalty_redemptions"("coupon_code");

-- CreateIndex
CREATE INDEX "loyalty_redemptions_member_id_created_at_idx" ON "loyalty_redemptions"("member_id", "created_at" DESC);

-- CreateIndex
CREATE UNIQUE INDEX "loyalty_redemptions_member_id_request_key_key" ON "loyalty_redemptions"("member_id", "request_key");

-- CreateIndex
CREATE INDEX "loyalty_complaints_member_id_created_at_idx" ON "loyalty_complaints"("member_id", "created_at" DESC);

-- CreateIndex
CREATE INDEX "loyalty_adjustments_status_created_at_idx" ON "loyalty_adjustments"("status", "created_at");

-- CreateIndex
CREATE UNIQUE INDEX "uq_wishlists_user" ON "wishlists"("user_id");

-- CreateIndex
CREATE INDEX "idx_wishlists_user_id" ON "wishlists"("user_id");

-- CreateIndex
CREATE UNIQUE INDEX "payment_attempts_provider_transaction_key" ON "payment_attempts"("provider_transaction");

-- CreateIndex
CREATE INDEX "payment_attempts_order_id_status_idx" ON "payment_attempts"("order_id", "status");

-- AddForeignKey
ALTER TABLE "addresses" ADD CONSTRAINT "addresses_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "audit_logs" ADD CONSTRAINT "audit_logs_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "buyer_features" ADD CONSTRAINT "buyer_features_buyer_id_fkey" FOREIGN KEY ("buyer_id") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "buyer_profiles" ADD CONSTRAINT "buyer_profiles_buyer_id_fkey" FOREIGN KEY ("buyer_id") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "cart_items" ADD CONSTRAINT "cart_items_cart_id_fkey" FOREIGN KEY ("cart_id") REFERENCES "carts"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "cart_items" ADD CONSTRAINT "cart_items_product_id_fkey" FOREIGN KEY ("product_id") REFERENCES "products"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "cart_items" ADD CONSTRAINT "cart_items_variant_id_fkey" FOREIGN KEY ("variant_id") REFERENCES "product_variants"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "carts" ADD CONSTRAINT "carts_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "categories" ADD CONSTRAINT "categories_parent_id_fkey" FOREIGN KEY ("parent_id") REFERENCES "categories"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "coupon_categories" ADD CONSTRAINT "coupon_categories_category_id_fkey" FOREIGN KEY ("category_id") REFERENCES "categories"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "coupon_categories" ADD CONSTRAINT "coupon_categories_coupon_id_fkey" FOREIGN KEY ("coupon_id") REFERENCES "coupons"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "ml_training_runs" ADD CONSTRAINT "ml_training_runs_model_id_fkey" FOREIGN KEY ("model_id") REFERENCES "ml_models"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "notifications" ADD CONSTRAINT "notifications_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "order_items" ADD CONSTRAINT "order_items_order_id_fkey" FOREIGN KEY ("order_id") REFERENCES "orders"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "order_items" ADD CONSTRAINT "order_items_product_id_fkey" FOREIGN KEY ("product_id") REFERENCES "products"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "order_items" ADD CONSTRAINT "order_items_variant_id_fkey" FOREIGN KEY ("variant_id") REFERENCES "product_variants"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "order_status_history" ADD CONSTRAINT "order_status_history_changed_by_fkey" FOREIGN KEY ("changed_by") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "order_status_history" ADD CONSTRAINT "order_status_history_order_id_fkey" FOREIGN KEY ("order_id") REFERENCES "orders"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "orders" ADD CONSTRAINT "orders_buyer_id_fkey" FOREIGN KEY ("buyer_id") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "orders" ADD CONSTRAINT "orders_shipping_address_id_fkey" FOREIGN KEY ("shipping_address_id") REFERENCES "addresses"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "orders" ADD CONSTRAINT "orders_shop_id_fkey" FOREIGN KEY ("shop_id") REFERENCES "shops"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "payments" ADD CONSTRAINT "payments_order_id_fkey" FOREIGN KEY ("order_id") REFERENCES "orders"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "product_images" ADD CONSTRAINT "product_images_product_id_fkey" FOREIGN KEY ("product_id") REFERENCES "products"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "product_variants" ADD CONSTRAINT "product_variants_product_id_fkey" FOREIGN KEY ("product_id") REFERENCES "products"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "products" ADD CONSTRAINT "products_category_id_fkey" FOREIGN KEY ("category_id") REFERENCES "categories"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "products" ADD CONSTRAINT "products_shop_id_fkey" FOREIGN KEY ("shop_id") REFERENCES "shops"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "recommendation_actions" ADD CONSTRAINT "recommendation_actions_recommendation_id_fkey" FOREIGN KEY ("recommendation_id") REFERENCES "recommendations"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "recommendation_actions" ADD CONSTRAINT "recommendation_actions_seller_id_fkey" FOREIGN KEY ("seller_id") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "recommendations" ADD CONSTRAINT "recommendations_prediction_id_fkey" FOREIGN KEY ("prediction_id") REFERENCES "risk_predictions"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "returns" ADD CONSTRAINT "returns_order_id_fkey" FOREIGN KEY ("order_id") REFERENCES "orders"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "reviews" ADD CONSTRAINT "reviews_buyer_id_fkey" FOREIGN KEY ("buyer_id") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "reviews" ADD CONSTRAINT "reviews_order_id_fkey" FOREIGN KEY ("order_id") REFERENCES "orders"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "reviews" ADD CONSTRAINT "reviews_product_id_fkey" FOREIGN KEY ("product_id") REFERENCES "products"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "risk_explanations" ADD CONSTRAINT "risk_explanations_prediction_id_fkey" FOREIGN KEY ("prediction_id") REFERENCES "risk_predictions"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "risk_predictions" ADD CONSTRAINT "risk_predictions_buyer_id_fkey" FOREIGN KEY ("buyer_id") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "risk_predictions" ADD CONSTRAINT "risk_predictions_model_id_fkey" FOREIGN KEY ("model_id") REFERENCES "ml_models"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "risk_predictions" ADD CONSTRAINT "risk_predictions_order_id_fkey" FOREIGN KEY ("order_id") REFERENCES "orders"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "shipments" ADD CONSTRAINT "shipments_order_id_fkey" FOREIGN KEY ("order_id") REFERENCES "orders"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "shop_members" ADD CONSTRAINT "shop_members_shop_id_fkey" FOREIGN KEY ("shop_id") REFERENCES "shops"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "shop_members" ADD CONSTRAINT "shop_members_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "shops" ADD CONSTRAINT "shops_owner_id_fkey" FOREIGN KEY ("owner_id") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "user_roles" ADD CONSTRAINT "user_roles_role_id_fkey" FOREIGN KEY ("role_id") REFERENCES "roles"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "user_roles" ADD CONSTRAINT "user_roles_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "password_reset_tokens" ADD CONSTRAINT "password_reset_tokens_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "loyalty_members" ADD CONSTRAINT "loyalty_members_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "loyalty_point_transactions" ADD CONSTRAINT "loyalty_point_transactions_member_id_fkey" FOREIGN KEY ("member_id") REFERENCES "loyalty_members"("user_id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "loyalty_point_transactions" ADD CONSTRAINT "loyalty_point_transactions_rule_version_id_fkey" FOREIGN KEY ("rule_version_id") REFERENCES "loyalty_rule_versions"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "loyalty_point_lots" ADD CONSTRAINT "loyalty_point_lots_transaction_id_fkey" FOREIGN KEY ("transaction_id") REFERENCES "loyalty_point_transactions"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "loyalty_redemptions" ADD CONSTRAINT "loyalty_redemptions_member_id_fkey" FOREIGN KEY ("member_id") REFERENCES "loyalty_members"("user_id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "loyalty_redemptions" ADD CONSTRAINT "loyalty_redemptions_reward_id_fkey" FOREIGN KEY ("reward_id") REFERENCES "loyalty_rewards"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "loyalty_complaints" ADD CONSTRAINT "loyalty_complaints_member_id_fkey" FOREIGN KEY ("member_id") REFERENCES "loyalty_members"("user_id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "loyalty_adjustments" ADD CONSTRAINT "loyalty_adjustments_member_id_fkey" FOREIGN KEY ("member_id") REFERENCES "loyalty_members"("user_id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "loyalty_adjustments" ADD CONSTRAINT "loyalty_adjustments_complaint_id_fkey" FOREIGN KEY ("complaint_id") REFERENCES "loyalty_complaints"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "wishlist_items" ADD CONSTRAINT "wishlist_items_product_id_fkey" FOREIGN KEY ("product_id") REFERENCES "products"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "wishlist_items" ADD CONSTRAINT "wishlist_items_wishlist_id_fkey" FOREIGN KEY ("wishlist_id") REFERENCES "wishlists"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "wishlists" ADD CONSTRAINT "wishlists_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;

-- AddForeignKey
ALTER TABLE "payment_attempts" ADD CONSTRAINT "payment_attempts_order_id_fkey" FOREIGN KEY ("order_id") REFERENCES "orders"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;


ALTER TABLE categories ADD CONSTRAINT ck_categories_status CHECK (status IN ('ACTIVE','INACTIVE'));
ALTER TABLE coupons ADD CONSTRAINT ck_coupons_discount_type CHECK (discount_type IN ('PERCENT','FIXED','FREE_SHIP'));
ALTER TABLE coupons ADD CONSTRAINT ck_coupons_status CHECK (status IN ('ACTIVE','INACTIVE','EXPIRED'));
ALTER TABLE ml_training_runs ADD CONSTRAINT ck_ml_training_runs_status CHECK (status IN ('RUNNING','SUCCESS','FAILED'));
ALTER TABLE notifications ADD CONSTRAINT ck_notifications_type CHECK (type IN ('ORDER_UPDATE','RISK_ALERT','PROMOTION','SYSTEM'));
ALTER TABLE order_status_history ADD CONSTRAINT ck_order_status_history_old_status CHECK (old_status IN ('PENDING','CONFIRMED','PROCESSING','SHIPPING','DELIVERED','COMPLETED','CANCELLED','RETURNED','FAILED','NON_RECEIVED'));
ALTER TABLE order_status_history ADD CONSTRAINT ck_order_status_history_new_status CHECK (new_status IN ('PENDING','CONFIRMED','PROCESSING','SHIPPING','DELIVERED','COMPLETED','CANCELLED','RETURNED','FAILED','NON_RECEIVED'));
ALTER TABLE orders ADD CONSTRAINT ck_orders_status CHECK (status IN ('PENDING','CONFIRMED','PROCESSING','SHIPPING','DELIVERED','COMPLETED','CANCELLED','RETURNED','FAILED','NON_RECEIVED'));
ALTER TABLE orders ADD CONSTRAINT ck_orders_payment_status CHECK (payment_status IN ('UNPAID','PAID','PARTIALLY_REFUNDED','REFUNDED','FAILED'));
ALTER TABLE payments ADD CONSTRAINT ck_payments_method CHECK (method IN ('COD','BANK_TRANSFER','CREDIT_CARD','E_WALLET'));
ALTER TABLE payments ADD CONSTRAINT ck_payments_status CHECK (status IN ('UNPAID','PAID','PARTIALLY_REFUNDED','REFUNDED','FAILED'));
ALTER TABLE products ADD CONSTRAINT ck_products_status CHECK (status IN ('ACTIVE','OUT_OF_STOCK','HIDDEN','DELETED'));
ALTER TABLE recommendation_actions ADD CONSTRAINT ck_recommendation_actions_decision CHECK (decision IN ('IGNORED','CANCELLED','REQUIRE_PREPAYMENT','BLOCKED_BUYER','CONTACTED_BUYER'));
ALTER TABLE recommendations ADD CONSTRAINT ck_recommendations_action_type CHECK (action_type IN ('REQUIRE_PREPAYMENT','FLAG_FOR_REVIEW','LIMIT_COD','BLOCK_BUYER','SEND_WARNING','NO_ACTION'));
ALTER TABLE returns ADD CONSTRAINT ck_returns_status CHECK (status IN ('REQUESTED','APPROVED','REJECTED','COMPLETED'));
ALTER TABLE risk_explanations ADD CONSTRAINT ck_risk_explanations_impact_direction CHECK (impact_direction IN ('POSITIVE','NEGATIVE','NEUTRAL'));
ALTER TABLE risk_predictions ADD CONSTRAINT ck_risk_predictions_risk_level CHECK (risk_level IN ('LOW','MEDIUM','HIGH','CRITICAL'));
ALTER TABLE shipments ADD CONSTRAINT ck_shipments_status CHECK (status IN ('PENDING','PICKED_UP','IN_TRANSIT','DELIVERED','FAILED_DELIVERY','RETURNED_TO_SHOP'));
ALTER TABLE shops ADD CONSTRAINT ck_shops_status CHECK (status IN ('ACTIVE','SUSPENDED','CLOSED'));
ALTER TABLE users ADD CONSTRAINT ck_users_status CHECK (status IN ('ACTIVE','SUSPENDED','DELETED'));
CREATE UNIQUE INDEX uq_addresses_default ON addresses(user_id) WHERE is_default;
CREATE UNIQUE INDEX uq_product_images_primary ON product_images(product_id) WHERE is_primary;
CREATE UNIQUE INDEX uq_ml_models_active_per_name ON ml_models(model_name) WHERE is_active;
CREATE UNIQUE INDEX ux_loyalty_adjustments_request_key ON loyalty_adjustments(request_key) WHERE request_key IS NOT NULL;
ALTER TABLE loyalty_rule_versions ADD CONSTRAINT ck_loyalty_config_json CHECK (config IS JSON);
ALTER TABLE audit_logs ADD CONSTRAINT ck_audit_json CHECK ((old_data IS NULL OR old_data IS JSON) AND (new_data IS NULL OR new_data IS JSON));
ALTER TABLE loyalty_rule_versions ADD CONSTRAINT ck_loyalty_rule_status CHECK (status IN ('DRAFT','SUBMITTED','PUBLISHED'));
ALTER TABLE loyalty_complaints ADD CONSTRAINT ck_loyalty_complaint_status CHECK (status IN ('OPEN','IN_REVIEW','RESOLVED','REJECTED'));
ALTER TABLE loyalty_adjustments ADD CONSTRAINT ck_loyalty_adjustment_status CHECK (status IN ('PENDING','APPROVED','REJECTED'));
ALTER TABLE loyalty_point_transactions ADD CONSTRAINT ck_loyalty_transaction_kind CHECK (kind IN ('EARN','REDEEM','ADJUSTMENT','EXPIRE','REVERSAL'));
ALTER TABLE loyalty_members ADD CONSTRAINT ck_loyalty_qualifying_spend CHECK (qualifying_spend>=0);
ALTER TABLE loyalty_rewards ADD CONSTRAINT ck_loyalty_tier_minimum CHECK (minimum_tier_spend>=0);
ALTER TABLE loyalty_point_lots ADD CONSTRAINT ck_lots_remaining CHECK (remaining>=0);
ALTER TABLE loyalty_rewards ADD CONSTRAINT ck_rewards_valid CHECK (points_cost>0 AND stock>=0 AND discount_value>0 AND min_order_value>=0 AND voucher_days BETWEEN 1 AND 365);
ALTER TABLE loyalty_adjustments ADD CONSTRAINT ck_adjustment_valid CHECK (points<>0 AND points BETWEEN -1000000 AND 1000000);
ALTER TABLE payment_attempts ADD CONSTRAINT ck_payment_attempt CHECK (amount>0 AND status IN ('PENDING','PAID','FAILED') AND provider IN ('VNPAY','MOMO') AND (status<>'PAID' OR (paid_at IS NOT NULL AND provider_transaction IS NOT NULL)));
ALTER TABLE password_reset_tokens ADD CONSTRAINT ck_password_reset_mail_state CHECK (mail_state IN ('PENDING','SENDING','SENT','FAILED','CANCELLED'));
ALTER TABLE system_settings ADD CONSTRAINT ck_settings_singleton CHECK (id=1);
ALTER TABLE system_settings ADD CONSTRAINT ck_settings_fee CHECK (shipping_fee>=0 AND free_shipping_threshold>=0);
CREATE FUNCTION reject_ledger_mutation() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN RAISE EXCEPTION 'Loyalty ledger is append-only' USING ERRCODE='23514'; END;
$$;
CREATE TRIGGER trg_loyalty_immutable_ledger BEFORE UPDATE OR DELETE ON loyalty_point_transactions FOR EACH ROW EXECUTE FUNCTION reject_ledger_mutation();
CREATE FUNCTION reject_published_rule_mutation() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF OLD.status='PUBLISHED' THEN RAISE EXCEPTION 'Published loyalty rules are immutable' USING ERRCODE='23514'; END IF;
 RETURN COALESCE(NEW, OLD);
END;
$$;
CREATE TRIGGER trg_loyalty_immutable_rule BEFORE UPDATE OR DELETE ON loyalty_rule_versions FOR EACH ROW EXECUTE FUNCTION reject_published_rule_mutation();


INSERT INTO roles(name) VALUES ('BUYER'), ('SELLER'), ('ADMIN') ON CONFLICT (name) DO NOTHING;
INSERT INTO system_settings(id,store_name,support_email,support_phone,store_address,shipping_fee,free_shipping_threshold)
VALUES(1,'RiskMind','','','',25000,500000) ON CONFLICT (id) DO NOTHING;
INSERT INTO loyalty_rule_versions(name,status,config,effective_at,published_at)
SELECT 'Loyalty V1','PUBLISHED',
'{"spendPerPoint":10000,"expiryDays":365,"tierPeriodDays":365,"tiers":[{"code":"BRONZE","name":"Đồng","minimumSpend":0,"multiplierBps":10000},{"code":"SILVER","name":"Bạc","minimumSpend":2000000,"multiplierBps":11000},{"code":"GOLD","name":"Vàng","minimumSpend":10000000,"multiplierBps":12500},{"code":"PLATINUM","name":"Bạch kim","minimumSpend":30000000,"multiplierBps":15000}]}',
CURRENT_TIMESTAMP,CURRENT_TIMESTAMP
WHERE NOT EXISTS (SELECT 1 FROM loyalty_rule_versions WHERE status='PUBLISHED');


COMMIT;