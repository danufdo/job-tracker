-- Add the 'discarded' job status (one-time script for existing projects).
alter type public.app_status add value if not exists 'discarded';
