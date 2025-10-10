import { Routes, Route, Link } from "react-router-dom";

function Home() {
  return (
    <div className="min-h-screen grid place-items-center p-6">
      <h1 className="text-3xl font-bold text-blue-600">Tailwind v3 working ✅</h1>
    </div>
  );
}

function Login() {
  return (
    <div className="min-h-screen grid place-items-center p-6">
      <h1 className="text-2xl font-semibold">Login</h1>
    </div>
  );
}

export default function App() {
  return (
    <div>
      <header className="p-4 flex justify-between border-b">
        <Link to="/" className="font-bold">Queue Waiter</Link>
        <nav className="space-x-4">
          <Link to="/" className="underline">Home</Link>
          <Link to="/login" className="underline">Login</Link>
        </nav>
      </header>
      <Routes>
        <Route path="/" element={<Home />} />
        <Route path="/login" element={<Login />} />
      </Routes>
    </div>
  );
}