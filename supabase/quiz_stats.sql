-- 퀴즈 참여 집계 (2026-12-06, 3차 짝 피드백 반영)
-- Supabase 대시보드 → SQL Editor에 붙여 넣고 Run. 여러 번 실행해도 안전하게 작성.
-- 저장하는 것: 문항별 정답 여부(예: "101101")와 점수, 시각. 이름·IP 등 개인정보는 저장하지 않음.

create table if not exists public.quiz_attempts (
  id bigint generated always as identity primary key,
  answers text not null check (answers ~ '^[01]{6}$'),
  score smallint not null check (score between 0 and 6),
  created_at timestamptz not null default now()
);

alter table public.quiz_attempts enable row level security;
alter table public.quiz_attempts force row level security;

-- 방문자(anon)는 "추가"만 가능. 조회·수정·삭제는 불가 (방명록 때 발견한 삭제 구멍 재발 방지)
revoke all on public.quiz_attempts from anon, authenticated;
grant insert (answers, score) on public.quiz_attempts to anon;

drop policy if exists "anon can insert quiz attempts" on public.quiz_attempts;
create policy "anon can insert quiz attempts" on public.quiz_attempts
  for insert to anon
  with check (score = length(replace(answers, '0', '')));  -- 점수와 정답 개수가 맞아야 저장

-- 집계만 공개: 참여 횟수, 평균 점수, 문항별 정답률(%)
create or replace function public.quiz_stats()
returns json
language sql
stable
security definer
set search_path = public
as $$
  select json_build_object(
    'attempts', (select count(*) from public.quiz_attempts),
    'avg', (select coalesce(round(avg(score)::numeric, 2), 0) from public.quiz_attempts),
    'rates', (
      select coalesce(json_agg(rate order by i), '[]'::json)
      from (
        select i, round(100.0 * avg(substr(answers, i, 1)::int)) as rate
        from public.quiz_attempts, generate_series(1, 6) as i
        group by i
      ) t
    )
  );
$$;

revoke all on function public.quiz_stats() from public;
grant execute on function public.quiz_stats() to anon;
