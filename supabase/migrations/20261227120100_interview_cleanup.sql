select cron.schedule('xch-interview-expiry','*/15 * * * *',$job$
 delete from public.interview_briefs where expires<=now();
$job$);
