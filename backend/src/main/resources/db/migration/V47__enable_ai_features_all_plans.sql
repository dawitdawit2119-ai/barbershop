-- V47: Enable AI features across all SaaS subscription plans so AI assistant & recommendations work for all organizations.

UPDATE subscription_plans
SET feature_ai = TRUE;
