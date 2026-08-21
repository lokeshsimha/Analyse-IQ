export const BACKEND_END_POINT =
  import.meta.env.VITE_BACKEND_URL?.replace(/\/$/, "") ?? "http://localhost:5000/CSV"
