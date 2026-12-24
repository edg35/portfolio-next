import { fromNodeProviderChain } from '@aws-sdk/credential-providers';
import { AwsClient } from 'aws4fetch';

const TIMEOUT_MS = 12_000;

const credentials = fromNodeProviderChain();

/**
 * Calls the tracking API. In production (ANALYTICS_SIGNED=true) the request is
 * signed with the site's own AWS role; elsewhere it is sent unsigned.
 */
export async function callAnalytics(init: { method: 'GET' | 'POST'; body?: string }): Promise<Response> {
  const url = process.env.LAMBDA_URL;
  if (!url) throw new Error('LAMBDA_URL environment variable is not set');

  const request: RequestInit = {
    ...init,
    headers: { 'Content-Type': 'application/json' },
    cache: 'no-store',
  };
  const signal = AbortSignal.timeout(TIMEOUT_MS);

  if (process.env.ANALYTICS_SIGNED !== 'true') {
    return fetch(url, { ...request, signal });
  }

  const { accessKeyId, secretAccessKey, sessionToken } = await credentials();
  const client = new AwsClient({ accessKeyId, secretAccessKey, sessionToken, service: 'execute-api' });
  return fetch(await client.sign(url, request), { signal });
}
