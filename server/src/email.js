import { promises as fs } from 'node:fs';

export const OTP_EMAIL_SUBJECT = 'FinFlow 验证码';
const RESEND_ENDPOINT = 'https://api.resend.com/emails';
const RESEND_TIMEOUT_MS = 10_000;

const MODE_ACTIONS = Object.freeze({
  signin: '登录 FinFlow 账户',
  signup: '创建 FinFlow 账户',
  change_email: '更换 FinFlow 账户的邮箱地址',
  delete_account: '确认删除 FinFlow 账户',
});

export class EmailDeliveryError extends Error {
  constructor(code, message, options = {}) {
    super(message, options);
    this.name = 'EmailDeliveryError';
    this.code = code;
  }
}

function escapeHtml(value) {
  return String(value)
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');
}

/** Build the exact subject/text/html delivered by Resend and the dev outbox. */
export function buildOtpEmail({ code, mode }) {
  const action = MODE_ACTIONS[mode];
  if (!action) throw new Error(`Unknown email verification mode: ${mode}`);

  const subject = OTP_EMAIL_SUBJECT;
  const text = [
    '你好：',
    '',
    `你正在${action}。`,
    '',
    `验证码：${code}`,
    '',
    '验证码 10 分钟内有效，请勿将验证码转发给他人。',
    '',
    '如果这不是你本人的操作，请忽略此邮件。',
    '',
    'FinFlow',
  ].join('\n');

  const actionHtml = escapeHtml(action);
  const codeHtml = escapeHtml(code);
  const html = [
    '<!doctype html>',
    '<html lang="zh-CN">',
    '<head><meta charset="utf-8"><title>FinFlow 验证码</title></head>',
    '<body style="margin:0;padding:24px;background:#f5f7fb;color:#182033;font-family:-apple-system,BlinkMacSystemFont,\'Segoe UI\',\'PingFang SC\',\'Microsoft YaHei\',sans-serif;">',
    '<div style="max-width:520px;margin:0 auto;padding:32px;background:#ffffff;border-radius:16px;">',
    '<p style="margin:0 0 16px;font-size:16px;line-height:1.6;">你好：</p>',
    `<p style="margin:0 0 16px;font-size:16px;line-height:1.6;">你正在${actionHtml}。</p>`,
    '<p style="margin:0 0 8px;font-size:14px;color:#5c6880;">验证码</p>',
    `<p style="margin:0 0 20px;font-size:32px;font-weight:700;letter-spacing:8px;line-height:1.2;">${codeHtml}</p>`,
    '<p style="margin:0 0 16px;font-size:14px;line-height:1.6;color:#5c6880;">验证码 10 分钟内有效，请勿将验证码转发给他人。</p>',
    '<p style="margin:0 0 16px;font-size:14px;line-height:1.6;color:#5c6880;">如果这不是你本人的操作，请忽略此邮件。</p>',
    '<p style="margin:0;font-size:14px;color:#5c6880;">FinFlow</p>',
    '</div>',
    '</body>',
    '</html>',
  ].join('\n');

  return { subject, text, html };
}

/**
 * Select exactly one delivery channel:
 *   1. Resend when both RESEND_API_KEY and AUTH_EMAIL_FROM are configured.
 *   2. The local file outbox when AUTH_DEV_OUTBOX=1.
 *   3. Unavailable (the service answers 503 and stores no challenge).
 */
export function createEmailSender(config, { fetchImpl = globalThis.fetch, logger = console } = {}) {
  const channel =
    config.resendApiKey && config.emailFrom
      ? 'resend'
      : config.devOutbox
        ? 'dev_outbox'
        : 'unavailable';

  if (channel === 'dev_outbox') {
    logger?.warn?.(
      `[finflow-auth] WARNING: AUTH_DEV_OUTBOX=1 is enabled; verification emails are appended in plaintext to ${config.outboxPath}. Use this only for local development and never in production.`,
    );
  } else if (channel === 'unavailable') {
    logger?.warn?.(
      '[finflow-auth] No email provider is configured. Verification code requests will return 503 until RESEND_API_KEY + AUTH_EMAIL_FROM or AUTH_DEV_OUTBOX=1 is set.',
    );
  } else if (typeof fetchImpl !== 'function') {
    throw new Error('Resend is configured but no fetch implementation is available.');
  }

  let outboxPermissionsChecked = false;

  async function sendViaResend({ to, subject, text, html }) {
    let response;
    try {
      response = await fetchImpl(RESEND_ENDPOINT, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${config.resendApiKey}`,
          'Content-Type': 'application/json',
          Accept: 'application/json',
        },
        body: JSON.stringify({
          from: config.emailFrom,
          to: [to],
          subject,
          text,
          html,
        }),
        signal: AbortSignal.timeout(RESEND_TIMEOUT_MS),
      });
    } catch (error) {
      logger?.error?.(`[finflow-auth] Resend request failed before a response was received (${error?.name ?? 'Error'}).`);
      throw new EmailDeliveryError('email_send_failed', 'The verification email could not be sent.', {
        cause: error,
      });
    }

    if (!response || !response.ok) {
      const status = response?.status ?? 'unknown';
      logger?.error?.(`[finflow-auth] Resend rejected the verification email (HTTP ${status}).`);
      throw new EmailDeliveryError('email_send_failed', 'The verification email could not be sent.');
    }
  }

  async function appendToOutbox({ to, subject, text, code, sentAt }) {
    const line = `${JSON.stringify({ to, subject, text, code, sentAt })}\n`;
    try {
      await fs.appendFile(config.outboxPath, line, { encoding: 'utf8', mode: 0o600 });
      if (!outboxPermissionsChecked) {
        outboxPermissionsChecked = true;
        try {
          await fs.chmod(config.outboxPath, 0o600);
        } catch {
          // Not supported on Windows / some filesystems.
        }
      }
    } catch (error) {
      logger?.error?.('[finflow-auth] Could not write the development outbox.');
      throw new EmailDeliveryError('email_send_failed', 'The verification email could not be sent.', {
        cause: error,
      });
    }
  }

  async function sendOtp({ to, mode, code, nowMs }) {
    const { subject, text, html } = buildOtpEmail({ code, mode });

    if (channel === 'resend') {
      await sendViaResend({ to, subject, text, html });
      return;
    }
    if (channel === 'dev_outbox') {
      await appendToOutbox({
        to,
        subject,
        text,
        code,
        sentAt: new Date(nowMs).toISOString(),
      });
      return;
    }
    throw new EmailDeliveryError(
      'email_unavailable',
      'Email delivery is not configured on this server.',
    );
  }

  return {
    channel,
    emailConfigured: channel === 'resend',
    sendOtp,
  };
}
