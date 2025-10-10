import { Link, Outlet } from "react-router-dom";
export default function MainLayout() {
  return (
    <div>
      <header className="p-4 flex justify-between border-b">
        <Link to="/" className="font-bold">
          Queue Waiter
        </Link>
        <nav className="space-x-4">
          <Link to="/" className="underline">
            Home
          </Link>
          <Link to="/login" className="underline">
            Login
          </Link>
        </nav>
      </header>
      <Outlet />
    </div>
  );
}
