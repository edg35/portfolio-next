import { NextRequest, NextResponse } from 'next/server';
import { callAnalytics } from '@/lib/analytics';

const NO_STORE = { 'Cache-Control': 'no-store' };
// Amplify's CDN keeps the stats for a minute; browsers always ask the CDN.
const CACHE_ONE_MINUTE = { 'Cache-Control': 'public, max-age=0, s-maxage=60' };

function failure(error: string, status: number) {
  return NextResponse.json({ error }, { status, headers: NO_STORE });
}

// GET - Fetch live analytics data
export async function GET() {
  if (!process.env.LAMBDA_URL) return failure('Analytics service not configured', 503);

  try {
    const response = await callAnalytics({ method: 'GET' });
    if (!response.ok) throw new Error(`Tracking API returned ${response.status}`);

    const data = await response.json();
    return NextResponse.json(
      {
        total_views: data.total_views,
        current_month_views: data.current_month_views,
        total_downloads: data.total_downloads,
      },
      { headers: CACHE_ONE_MINUTE }
    );
  } catch (error) {
    console.error('Error fetching analytics:', error);
    return failure('Failed to fetch analytics data', 500);
  }
}

// POST - Add page view or resume download
export async function POST(request: NextRequest) {
  if (!process.env.LAMBDA_URL) return failure('Analytics service not configured', 503);

  const body = await request.json().catch(() => null);
  const type = body?.type;
  if (type !== 'view' && type !== 'download') {
    return failure('Invalid type. Must be "view" or "download"', 400);
  }

  try {
    const response = await callAnalytics({ method: 'POST', body: JSON.stringify({ type }) });
    if (!response.ok) throw new Error(`Tracking API returned ${response.status}`);

    const result = await response.json();
    return NextResponse.json({ message: result.message, success: true }, { headers: NO_STORE });
  } catch (error) {
    console.error('Error updating analytics:', error);
    return failure('Failed to update analytics', 500);
  }
}
