const assert = require('node:assert/strict');
const project = 'demo-hidroponik-whitelist';
const origin = 'http://127.0.0.1:9009';
function token(email, verified = true, provider = 'google.com', uid = 'member') {
  const encode = value => Buffer.from(JSON.stringify(value)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  return encode({alg: 'none', typ: 'JWT'}) + '.' + encode({iss: 'https://securetoken.google.com/' + project, aud: project, sub: uid, user_id: uid, iat: now, exp: now + 3600, auth_time: now, email, email_verified: verified, firebase: {sign_in_provider: provider, identities: {email: [email]}}}) + '.';
}
async function request(path, {jwt, admin = false, method = 'GET', body, headers = {}} = {}) {
  const url = new URL(path + '.json', origin);
  url.searchParams.set('ns', project + '-default-rtdb');
  if (jwt) url.searchParams.set('auth', jwt);
  const response = await fetch(url, {method, headers: {...headers, ...(admin ? {Authorization: 'Bearer owner'} : {}), 'Content-Type': 'application/json'}, body: body === undefined ? undefined : JSON.stringify(body)});
  return {status: response.status, body: await response.text(), headers: response.headers};
}
async function main() {
  const rules = JSON.parse(require('node:fs').readFileSync(require('node:path').join(__dirname, '../firebase/database.rules.json')));
  assert.equal((await request('/.settings/rules', {admin: true, method: 'PUT', body: rules})).status, 200);
  assert.equal((await request('/', {admin: true, method: 'PUT', body: {allowed_users: {member: true, revoked: false, text: 'true'}, allowed_emails: {'email-only@gmail%2Ecom': true}, allowed_devices: {device: true}, hidroponik: {command: ''}}})).status, 200);
  const member = token('Member.Satu@Gmail.COM');
  for (const [description, jwt, expected] of [
    ['listed verified Google UID', member, 200],
    ['same UID after email change', token('changed@gmail.com'), 200],
    ['different UID with same email', token('Member.Satu@Gmail.COM', true, 'google.com', 'outsider'), 401],
    ['unlisted UID', token('outsider@gmail.com', true, 'google.com', 'outsider'), 401],
    ['unverified email', token('member.satu@gmail.com', false), 401],
    ['password provider', token('member.satu@gmail.com', true, 'password'), 401],
    ['false entry', token('revoked@gmail.com', true, 'google.com', 'revoked'), 401],
    ['string true entry', token('text@gmail.com', true, 'google.com', 'text'), 401],
    ['email-only permission', token('email-only@gmail.com', true, 'google.com', 'email-only'), 401],
    ['anonymous', undefined, 401],
  ]) {
    const result = await request('/hidroponik/telemetry', {jwt});
    assert.equal(result.status, expected, description + ': ' + result.body);
    console.log('PASS:', description);
  }
  const ownPath = '/allowed_users/member';
  assert.equal((await request(ownPath, {jwt: member})).body, 'true');
  assert.equal((await request('/allowed_users', {jwt: member})).status, 401);
  assert.equal((await request(ownPath, {jwt: member, method: 'PUT', body: false})).status, 401);
  assert.equal((await request('/allowed_users/other', {jwt: member})).status, 401);
  console.log('PASS: own entry readable; list, other entries and edits denied');
  const before = await request('/hidroponik/command', {jwt: member, headers: {'X-Firebase-ETag': 'true'}});
  assert.equal((await request('/hidroponik/command', {jwt: member, method: 'PUT', body: 'SETPOMPA:0', headers: {'if-match': before.headers.get('etag')}})).status, 200);
  assert.equal((await request('/hidroponik/command', {jwt: token('outsider@gmail.com', true, 'google.com', 'outsider'), method: 'PUT', body: 'SETPOMPA:1'})).status, 401);
  assert.equal((await request('/hidroponik/command', {jwt: token('device@local.test', true, 'password', 'device'), method: 'PUT', body: ''})).status, 200);
  console.log('PASS: listed UID conditional command accepted; outsider denied; device clear retained');
  const fcmPath = '/fcm_tokens/member/t_0123456789abcdef';
  const validTokenPayload = {token: 'fcm-device-token-abc', platform: 'android', updated_at: Date.now()};
  assert.equal((await request(fcmPath, {jwt: member, method: 'PUT', body: validTokenPayload})).status, 200);
  assert.equal((await request(fcmPath, {jwt: member})).status, 200);
  assert.equal((await request('/fcm_tokens/other/t_0123456789abcdef', {jwt: member, method: 'PUT', body: validTokenPayload})).status, 401);
  assert.equal((await request(fcmPath, {jwt: token('outsider@gmail.com', true, 'google.com', 'outsider'), method: 'PUT', body: validTokenPayload})).status, 401);
  assert.equal((await request(fcmPath, {jwt: token('device@local.test', true, 'password', 'device'), method: 'PUT', body: validTokenPayload})).status, 401);
  assert.equal((await request('/fcm_tokens/member/bad-key', {jwt: member, method: 'PUT', body: validTokenPayload})).status, 401);
  assert.equal((await request(fcmPath, {jwt: member, method: 'PUT', body: {...validTokenPayload, extra: 1}})).status, 401);
  assert.equal((await request(fcmPath, {jwt: member, method: 'DELETE'})).status, 200);
  console.log('PASS: fcm_tokens owner-only validated write/delete accepted; cross-user/outsider/device/invalid denied');
}
main().catch(error => {console.error(error.message); process.exitCode = 1;});
