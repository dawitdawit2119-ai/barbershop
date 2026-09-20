export { login, logout, request } from './http';
import { erpApi } from './api/erp';
import { financeApi } from './api/finance';
import { payrollApi } from './api/payroll';
import { platformApi } from './api/platform';

/** Facade kept for existing imports — prefer domain modules under `lib/api/` for new code. */
export const api = {
  ...erpApi,
  ...financeApi,
  ...payrollApi,
  ...platformApi,
};
