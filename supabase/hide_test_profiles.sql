-- Hide test / internal accounts from search, suggestions and traveler lists.
-- Applied 2026-12-19. To hide an account: update profiles set hidden = true where id = '<uuid>';
alter table public.profiles add column if not exists hidden boolean not null default false;
create or replace view public.profiles_view with (security_invoker = true) as
 SELECT p.id, p.name, p.username, p.avatar_url, p.created_at, p.bio, p.home, p.cover_url, p.countries, p.verified, p.next_place_id,
    ( SELECT count(*) FROM follows f WHERE f.following_id = p.id) AS followers,
    ( SELECT count(*) FROM follows f WHERE f.follower_id = p.id) AS following,
    ( SELECT count(*) FROM trip_members t WHERE t.user_id = p.id) AS trips,
    COALESCE(s.places_visited, 0) AS places_visited,
    COALESCE(s.visited_countries, '{}'::text[]) AS visited_countries
   FROM profiles p
     LEFT JOIN traveler_stats s ON s.user_id = p.id
  WHERE NOT p.hidden OR p.id = auth.uid();
