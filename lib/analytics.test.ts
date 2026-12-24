import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import { callAnalytics } from './analytics.ts';

const realFetch = globalThis.fetch;
let sent: Request;

beforeEach(() => {
  process.env.LAMBDA_URL = 'https://abc.execute-api.us-east-2.amazonaws.com/default/portfolio-handler';
  process.env.AWS_ACCESS_KEY_ID = 'AKIDEXAMPLE';
  process.env.AWS_SECRET_ACCESS_KEY = 'example-secret';
  process.env.AWS_SESSION_TOKEN = 'example-token';
  delete process.env.ANALYTICS_SIGNED;
  globalThis.fetch = async (input, init) => {
    sent = new Request(input, init);
    return new Response('{}');
  };
});

afterEach(() => {
  globalThis.fetch = realFetch;
});

test('sends unsigned requests by default', async () => {
  await callAnalytics({ method: 'POST', body: '{"type":"view"}' });
  assert.equal(sent.headers.get('authorization'), null);
  assert.equal(await sent.text(), '{"type":"view"}');
});

test('signs for API Gateway when ANALYTICS_SIGNED is true', async () => {
  process.env.ANALYTICS_SIGNED = 'true';
  await callAnalytics({ method: 'POST', body: '{"type":"view"}' });
  assert.match(
    sent.headers.get('authorization') ?? '',
    /^AWS4-HMAC-SHA256 Credential=AKIDEXAMPLE\/\d{8}\/us-east-2\/execute-api\/aws4_request/,
  );
  assert.equal(sent.headers.get('x-amz-security-token'), 'example-token');
  assert.equal(sent.method, 'POST');
  assert.equal(await sent.text(), '{"type":"view"}');
});

test('fails clearly when the API address is missing', async () => {
  delete process.env.LAMBDA_URL;
  await assert.rejects(callAnalytics({ method: 'GET' }), /LAMBDA_URL/);
});
