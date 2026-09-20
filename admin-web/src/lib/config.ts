// Docker compose maps host 8090 → backend 8080. Local `bootRun` often uses 8080.
export const API_URL = process.env.NEXT_PUBLIC_API_URL ?? 'http://localhost:8090/api/v1';

export const DEMO = {
  boleBranchId: '22222222-2222-2222-2222-222222222222',
  dawitBarberId: '44444444-4444-4444-4444-111111111111',
  abelBarberId: '44444444-4444-4444-4444-222222222222',
  yonatanBarberId: '44444444-4444-4444-4444-333333333333',
  adminUserId: '88888888-8888-8888-8888-111111111111',
};
