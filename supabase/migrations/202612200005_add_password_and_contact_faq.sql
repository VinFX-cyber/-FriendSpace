-- Expand Vin AI Support coverage for account contact changes, suspensions,
-- impersonation reports, upload troubleshooting and feedback.
-- Re-running safely replaces the trigger function and preserves support messages.

-- Fix natural-language account deletion phrase matching in Vin AI Support.
-- Safe to re-run; replaces only the trigger function. Existing support messages remain unchanged.

-- Expand Vin AI Support's free rule-based FAQ coverage.
-- Safe to re-run: replaces the trigger function without changing support data.

create or replace function public.vin_ai_support_auto_reply()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  message_text text := lower(coalesce(new.content, ''));
  reply_text text;
begin
  if new.sender_role <> 'customer' then
    return new;
  end if;

  if message_text ~ '(change|update|edit|new|add|link|connect|remove|delete|unlink).{0,30}(email|e-mail|phone|mobile|number)|(email|e-mail|phone|mobile|number).{0,30}(change|update|edit|add|link|connect|remove|delete|unlink)' then
    reply_text := 'For adding, changing or removing an email address or phone number, open account settings and look for the contact details option. Add or change details only to an email address or number you control, then complete any verification requested. Before removing an existing contact, make sure you have another verified way to access your account; if the app does not show a remove option, contact Support for review. Never send your password or verification code.';
  elsif message_text ~ '(suspend|suspended|suspension|disabled account|banned|ban appeal|appeal.*account)' then
    reply_text := 'If you believe your Vin App account was suspended or disabled by mistake, tell Support the username or profile link, when you noticed the restriction, and any notice shown. Do not create repeated accounts to bypass a restriction. A support team member must review and decide account appeals.';
  elsif message_text ~ '(fake account|impersonat|pretend to be me|someone using my name|stolen.*profile|copied.*profile)' then
    reply_text := 'To report a fake or impersonating account, send Support the profile name or link and briefly explain how it is pretending to be you or someone else. Do not share passwords, verification codes or identity documents in this chat unless Support provides a verified, secure process. The report may need human review.';
  elsif message_text ~ '(upload fail|can.t upload|cannot upload|won.t upload|uploading.*fail|stuck.*upload|photo.*not upload|video.*not upload|file.*too large)' then
    reply_text := 'If a photo or video will not upload, check your internet connection, confirm the file type is supported, and make sure the file is within the current upload limit. Try a smaller file or refresh the app. If it still fails, tell Support whether it is a photo or video, its approximate size, and the exact error.';
  elsif message_text ~ '(report.*bug|bug report|suggestion|feedback|feature request|new feature)' then
    reply_text := 'Thank you for helping improve Vin App. For a bug report, tell Support which page you were on, what you expected to happen, what happened instead, and any error text. For a suggestion, describe the feature and how it would help. Please do not include passwords or verification codes.';
  elsif message_text ~ '(delete|close|deactivate).{0,40}account|account.{0,40}(delete|close|deactivate)|remove my account' then
    reply_text := 'If you want to close your Vin App account, please tell us whether you mean permanently deleting the account or just taking a break. Do not share your password or verification code here. A permanent deletion request may need review by the support team.';
  elsif message_text ~ '(hello|hi|hey|good morning|good afternoon|good evening)' then
    reply_text := 'Hello! 👋 Welcome to Vin App Support. I’m Vin AI Support. Tell me what you need help with, and I’ll guide you where I can.';
  elsif message_text ~ '(payment|paid|charged|billing|refund|transaction|transfer|withdraw|deposit)' then
    reply_text := 'For a payment or transaction concern, please describe what you were trying to pay for, the amount and currency, the date, and any reference number shown. Never send your card PIN, full card number, banking password or one-time code. This assistant cannot verify or issue refunds; a support team member may need to review the details.';
  elsif message_text ~ '(sign.?up|register|create account|registration)' then
    reply_text := 'To create a Vin App account, open the app, choose Sign up, enter the requested details and follow the email verification instructions. If the verification email does not arrive, check spam/junk and confirm the address is correct. Never share your password or verification code.';
  elsif message_text ~ '(forgot|forgotten|reset|recover).{0,25}password|password.{0,25}(forgot|reset|recover)' then
    reply_text := 'If you forgot your Vin App password, open the login screen and choose Forgot password or Reset password. Enter the email address linked to your account and follow the reset link or instructions. Check your spam/junk folder. If you no longer have access to that email, contact Support for account-recovery review. Never share your password or reset code.';
  elsif message_text ~ '(login|log in|sign.?in|can.t access|locked out)' then
    reply_text := 'If you cannot log in, check your email and password, confirm your internet connection, and use the password-reset option if available. If it continues, reply with the exact error message. Never send your password or verification code.';
  elsif message_text ~ '(password|reset password|forgot password)' then
    reply_text := 'For a forgotten password, use the password-reset option on the login screen and follow the email instructions. Check your spam/junk folder too. Vin App Support will never ask for your password or one-time code.';
  elsif message_text ~ '(verify|verification|confirmation email|otp|code not|code isn.t|code isn’t)' then
    reply_text := 'If your verification email or code has not arrived, check spam/junk, confirm your email address or phone number, and wait briefly before requesting another code. Do not share one-time codes. If it still fails, tell us which verification step is failing.';
  elsif message_text ~ '(profile|profile picture|avatar|change my name|edit profile|bio)' then
    reply_text := 'To update your profile, open your profile page and use the available edit/profile-photo controls. If a change will not save, refresh the app, check your connection and try again. Tell us which field or button is causing trouble.';
  elsif message_text ~ '(reel|reels|short video|music|song|audio)' then
    reply_text := 'For Reels, open the Reels area and follow the create/upload controls shown there. If a video or song will not play, check your connection, try a supported file, and refresh the app. Tell us whether the issue happens while previewing, uploading or playing a Reel.';
  elsif message_text ~ '(group|groups|create a group|join a group)' then
    reply_text := 'Open the Groups area to view available groups or use Create a group if that option is available. If creating or joining a group fails, tell us what you tapped and the exact error shown.';
  elsif message_text ~ '(post|news feed|publish|upload photo|upload video|video upload)' then
    reply_text := 'To share a post, open the News Feed, use Create a post, add your text or supported media, then tap Post. If uploading fails, check your connection, file size and format, then try again. Tell us the exact error if it continues.';
  elsif message_text ~ '(message|chat|inbox|send a message)' then
    reply_text := 'To message someone, open Messages, choose the person you want to chat with, type your message and tap Send. If it does not send, check your connection and try again.';
  elsif message_text ~ '(friend request|add friend|friends|accept friend)' then
    reply_text := 'Find people through Search or the Friends area and send a request from their profile. Review incoming requests in Friend Requests. If a request gets stuck, refresh the page and try again.';
  elsif message_text ~ '(privacy|private|block|blocked|report|harass|abuse|fake account|scam)' then
    reply_text := 'If an account is bothering you, avoid sharing personal information, use the available block/report controls, and tell Support what happened. Include the profile name or link and a brief description, but do not post passwords, verification codes or sensitive financial details.';
  elsif message_text ~ '(marketplace|sell|listing|item|buyer|seller)' then
    reply_text := 'To list an item, open Marketplace and use Sell. Add a clear item name, description, price and category, then submit. Be cautious with buyers or sellers asking for advance fees, passwords or verification codes.';
  elsif message_text ~ '(advert|promot|boost|business)' then
    reply_text := 'For advertising or promoted posts, open the Advertise area and review the options currently shown in the app. If you have an advertising enquiry, describe your business and what you want to promote. Do not send passwords or payment-card PINs.';
  elsif message_text ~ '(notification|alert|push notification)' then
    reply_text := 'If notifications are missing, check that notifications are allowed for Vin App in your device/browser settings, then refresh the app. Some alerts may also appear inside the app. Tell us which notification you expected.';
  elsif message_text ~ '(bug|error|not working|doesn.t work|doesn’t work|crash|problem|stuck|slow)' then
    reply_text := 'I’m sorry you’re having trouble. Please tell us the page or button affected, what you tapped, and the exact error message. You can try refreshing the app and checking your connection. Never include your password or verification code.';
  else
    reply_text := 'Thanks for contacting Vin App Support. I’m Vin AI Support, the automatic FAQ assistant. I can help with registration, login, verification, profiles, Reels, groups, posts, messages, friend requests, privacy, Marketplace, notifications and advertising. Please describe the page and issue. If it needs account-specific action or human review, your message will remain in the support inbox for the team.';
  end if;

  insert into public.support_messages (user_id, sender_role, content)
  values (new.user_id, 'support', reply_text);

  return new;
end;
$$;
