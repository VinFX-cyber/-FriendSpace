-- Vin AI Support: immediate, free FAQ auto-replies.
-- This is a rule-based first version, not a generative AI model.
-- The trigger runs inside the database when a customer message is inserted,
-- so a reply is saved to the same support conversation immediately.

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
  -- Only answer customer messages; support replies never trigger another reply.
  if new.sender_role <> 'customer' then
    return new;
  end if;

  if message_text ~ '(hello|hi|hey|good morning|good afternoon|good evening)' then
    reply_text := 'Hello! 👋 Welcome to Vin App Support. I’m Vin AI Support. Tell me what you need help with, and I’ll do my best to guide you.';
  elsif message_text ~ '(sign.?up|register|create account|registration)' then
    reply_text := 'To create a Vin App account, open the app, choose Sign up, enter the requested details and follow the email verification instructions. If the verification email does not arrive, check your spam folder and confirm that the email address is correct. Never share your password or verification code with anyone.';
  elsif message_text ~ '(login|log in|sign.?in|can.t access|locked out)' then
    reply_text := 'If you cannot log in, check that your email and password are correct, confirm your internet connection, and try the password-reset option if available. If the problem continues, reply with the exact error message (but never send your password or verification code).';
  elsif message_text ~ '(password|reset password|forgot password)' then
    reply_text := 'For a forgotten password, use the password-reset option on the login screen and follow the email instructions. Check your spam folder too. Vin App Support will never ask you to send your password or one-time verification code.';
  elsif message_text ~ '(verify|verification|confirmation email|otp|code not|code isn.t|code isn’t)' then
    reply_text := 'If your verification email or code has not arrived, check your spam/junk folder, make sure the email or phone number is correct, and wait briefly before requesting another code. Do not share any one-time code with anyone. If it still fails, tell us which verification step is failing.';
  elsif message_text ~ '(post|news feed|publish|upload photo|upload video|video upload)' then
    reply_text := 'To share a post, open the News Feed, use the Create a post box, add your text or supported media, then tap Post. If uploading fails, check your connection, file size and file format, then try again. Tell us the exact error if it continues.';
  elsif message_text ~ '(message|chat|inbox|send a message)' then
    reply_text := 'To message someone, open Messages, choose the person you want to chat with, type your message and tap Send. If a message does not send, check your connection and try again. Please do not post private account details in a chat with someone you do not trust.';
  elsif message_text ~ '(friend request|add friend|friends|accept friend)' then
    reply_text := 'You can find people through Search or the Friends area and send a friend request from their profile. Incoming requests can be reviewed in Friend Requests. If a request gets stuck, refresh the page and try again.';
  elsif message_text ~ '(privacy|private|block|blocked|report)' then
    reply_text := 'You can manage available privacy and blocking options in Settings. If someone is harassing you or sharing harmful content, block the account and report the issue to Vin App Support. Do not share sensitive personal information publicly.';
  elsif message_text ~ '(marketplace|sell|listing|item)' then
    reply_text := 'To list an item, open Marketplace and use the Sell option. Add a clear item name, description, price and category, then submit the listing. Be careful with payment requests and never share your password or verification codes.';
  elsif message_text ~ '(advert|promot|boost|business)' then
    reply_text := 'Vin App provides advertising and promoted-post options as they become available. Open the Advertise area in the app to review the current options. If you have a payment or advertising issue, include the request details, but never send card PINs or passwords.';
  elsif message_text ~ '(bug|error|not working|doesn.t work|doesn’t work|crash|problem)' then
    reply_text := 'I’m sorry you’re having trouble. Please tell me which Vin App page or button is affected, what you tapped, and the exact error message you see. If possible, refresh the app and try once more. Do not include your password or verification code.';
  else
    reply_text := 'Thanks for contacting Vin App Support. I’m Vin AI Support, the automatic support assistant. I can currently help with account registration, login, verification, posts and uploads, messages, friend requests, privacy, Marketplace and advertising. Please describe the issue and the page where it happens. If it needs a human review, your message will remain in the support inbox for the team.';
  end if;

  insert into public.support_messages (user_id, sender_role, content)
  values (new.user_id, 'support', reply_text);

  return new;
end;
$$;

drop trigger if exists vin_ai_support_auto_reply_trigger on public.support_messages;

create trigger vin_ai_support_auto_reply_trigger
after insert on public.support_messages
for each row
when (new.sender_role = 'customer')
execute function public.vin_ai_support_auto_reply();
