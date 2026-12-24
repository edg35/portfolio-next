import type { Metadata } from "next";
import { Poppins } from "next/font/google";
import "./globals.css";
import "./mediaqueries.css";

const poppins = Poppins({
  weight: ["300", "400", "500", "600"],
  subsets: ["latin"],
  variable: "--font-poppins",
});

export const metadata: Metadata = {
  title: "Ethan Green - Portfolio",
  description: "Portfolio website of Ethan Green, a software developer specializing in web development and cloud computing.",
  icons: [],
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en" className={poppins.variable}>
      <body className="antialiased">
        {children}
      </body>
    </html>
  );
}
