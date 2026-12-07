-- Puente ATX Insights — datos ficticios para explorar el dashboard.
--
-- IMPORTANTE:
-- - Inserta eventos solamente en el entorno "preview".
-- - No modifica recursos, categorías ni usuarios.
-- - Incluye cruces entre condados para el panel "Uso entre condados" (requiere la migración 020).
-- - No contiene información personal.
-- - Puede ejecutarse nuevamente: primero elimina únicamente este mismo seed.
-- - Cubre hasta 180 días hacia atrás desde el momento en que se ejecuta: el periodo
--   "Últimos 90 días" tiene datos propios y también un periodo anterior de 90 días
--   con el que comparar. Las fechas se calculan con now(), así que vuelve a
--   ejecutarlo cuando quieras que los datos de demostración lleguen hasta hoy.
-- - Para retirarlo, ejecuta supabase/demo/clear_insights_preview.sql.

begin;

delete from public.analytics_events
where environment = 'preview'
  and metadata ->> 'demo_seed' = 'puente-atx-insights-v1';

create temporary table demo_sessions (
  session_number integer primary key,
  session_id uuid not null,
  language text not null,
  device_type text not null
) on commit drop;

insert into demo_sessions (session_number, session_id, language, device_type)
select
  number,
  gen_random_uuid(),
  case when number % 4 = 0 then 'en' else 'es' end,
  case
    when number % 10 < 6 then 'mobile'
    when number % 10 < 8 then 'desktop'
    else 'tablet'
  end
from generate_series(1, 180) as number;

create temporary table demo_categories (
  slug text primary key,
  current_searches integer not null,
  previous_searches integer not null,
  search_term text not null
) on commit drop;

insert into demo_categories values
  ('vivienda', 132, 68, 'ayuda con la renta'),
  ('comida', 116, 78, 'despensa cerca de mí'),
  ('salud', 88, 58, 'clínica comunitaria'),
  ('ayuda-legal', 72, 46, 'orientación legal'),
  ('recursos-financieros', 62, 42, 'ayuda para pagar recibos'),
  ('educacion', 50, 34, 'clases de inglés'),
  ('transporte', 42, 30, 'transporte económico'),
  ('otros-recursos', 36, 24, 'apoyo comunitario');

-- Búsquedas actuales. Veinticinco ZIP principales, más cuatro áreas occidentales
-- de baja actividad añadidas debajo, superan los umbrales del mapa:
-- al menos 20 búsquedas y 10 sesiones distintas.
insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  category_slug,
  area_code,
  search_term_normalized,
  search_result_count,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  'search_submitted',
  now() - ((1 + (sequence_number % 27))::text || ' days')::interval
        - ((sequence_number % 19)::text || ' hours')::interval,
  session.session_id,
  category.slug,
  (array['78617', '78653', '78660', '78701', '78702', '78703', '78704', '78721', '78723', '78724', '78727', '78729', '78741', '78744', '78745', '78747', '78748', '78749', '78750', '78751', '78752', '78753', '78754', '78757', '78758'])[
    1 + ((sequence_number + category_index) % 25)
  ],
  category.search_term,
  3 + ((sequence_number + category_index) % 18),
  session.language,
  session.device_type,
  '/recursos',
  'preview',
  1,
  jsonb_build_object('demo_seed', 'puente-atx-insights-v1')
from (
  select
    row_number() over (order by slug)::integer as category_index,
    slug,
    current_searches,
    search_term
  from demo_categories
) category
cross join lateral generate_series(1, category.current_searches) as sequence_number
join demo_sessions session
  on session.session_number = 1 + (
    ((sequence_number * 7) + (category.category_index * 13)) % 180
  );

-- Cuatro áreas occidentales con actividad baja, distribuidas visualmente y
-- todavía por encima de los umbrales de privacidad del mapa.
insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  category_slug,
  area_code,
  search_term_normalized,
  search_result_count,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  'search_submitted',
  now() - ((1 + ((sequence_number + area.area_index) % 27))::text || ' days')::interval
        - ((sequence_number % 11)::text || ' hours')::interval,
  session.session_id,
  'otros-recursos',
  area.area_code,
  'apoyo comunitario',
  4 + (sequence_number % 7),
  session.language,
  session.device_type,
  '/recursos',
  'preview',
  1,
  jsonb_build_object('demo_seed', 'puente-atx-insights-v1')
from (values
  (1, '78730'),
  (2, '78733'),
  (3, '78735'),
  (4, '78736')
) as area(area_index, area_code)
cross join generate_series(1, 20) as sequence_number
join demo_sessions session
  on session.session_number = 1 + (
    ((sequence_number * 7) + (area.area_index * 19)) % 180
  );

-- Búsquedas del periodo anterior para que las tendencias sean visibles.
insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  category_slug,
  area_code,
  search_term_normalized,
  search_result_count,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  'search_submitted',
  now() - ((31 + (sequence_number % 27))::text || ' days')::interval
        - ((sequence_number % 17)::text || ' hours')::interval,
  session.session_id,
  category.slug,
  (array['78617', '78653', '78660', '78701', '78702', '78703', '78704', '78721', '78723', '78724', '78727', '78729', '78741', '78744', '78745', '78747', '78748', '78749', '78750', '78751', '78752', '78753', '78754', '78757', '78758'])[
    1 + ((sequence_number + category_index) % 25)
  ],
  category.search_term,
  2 + ((sequence_number + category_index) % 15),
  session.language,
  session.device_type,
  '/recursos',
  'preview',
  1,
  jsonb_build_object('demo_seed', 'puente-atx-insights-v1')
from (
  select
    row_number() over (order by slug)::integer as category_index,
    slug,
    previous_searches,
    search_term
  from demo_categories
) category
cross join lateral generate_series(1, category.previous_searches) as sequence_number
join demo_sessions session
  on session.session_number = 1 + (
    ((sequence_number * 11) + (category.category_index * 17)) % 180
  );

-- Sesiones adicionales exclusivas del periodo anterior. Permiten visualizar
-- una disminución en el primer KPI sin alterar ninguna sesión real.
insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  category_slug,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  'category_selected',
  now() - ((31 + (sequence_number % 27))::text || ' days')::interval,
  gen_random_uuid(),
  (array['comida', 'vivienda', 'salud', 'transporte'])[
    1 + (sequence_number % 4)
  ],
  case when sequence_number % 4 = 0 then 'en' else 'es' end,
  case when sequence_number % 3 = 0 then 'desktop' else 'mobile' end,
  '/recursos',
  'preview',
  1,
  jsonb_build_object('demo_seed', 'puente-atx-insights-v1')
from generate_series(1, 140) as sequence_number;

-- Búsquedas sin resultados del periodo anterior. El volumen mayor hace que
-- el último KPI muestre una disminución roja en el periodo actual.
insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  search_term_normalized,
  search_result_count,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  event_name,
  now() - ((31 + (sequence_number % 27))::text || ' days')::interval,
  session.session_id,
  (array['ayuda para reparar techo', 'guardería nocturna', 'dentista gratis fin de semana', 'clases de computación', 'comida para mascotas'])[
    1 + (sequence_number % 5)
  ],
  0,
  session.language,
  session.device_type,
  '/recursos',
  'preview',
  1,
  jsonb_build_object('demo_seed', 'puente-atx-insights-v1')
from generate_series(1, 1200) as sequence_number
cross join lateral (
  values ('search_submitted'), ('search_no_results')
) as events(event_name)
join demo_sessions session
  on session.session_number = 1 + ((sequence_number * 41) % 180);

-- Búsquedas sin resultados actuales: cada término visible supera el mínimo de 5.
with terms(term, occurrences) as (
  values
    ('ayuda para reparar techo', 12),
    ('guardería nocturna', 10),
    ('dentista gratis fin de semana', 8),
    ('clases de computación', 7),
    ('comida para mascotas', 6)
)
insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  search_term_normalized,
  search_result_count,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  event_name,
  now() - ((1 + (sequence_number % 25))::text || ' days')::interval,
  session.session_id,
  terms.term,
  0,
  session.language,
  session.device_type,
  '/recursos',
  'preview',
  1,
  jsonb_build_object('demo_seed', 'puente-atx-insights-v1')
from terms
cross join lateral generate_series(1, terms.occurrences) as sequence_number
cross join lateral (
  values ('search_submitted'), ('search_no_results')
) as events(event_name)
join demo_sessions session
  on session.session_number = 1 + (
    (sequence_number * 19 + char_length(terms.term)) % 180
  );

-- Términos de bajo volumen: el dashboard los agrupa y no los revela.
with terms(term) as (
  values
    ('apoyo temporal uno'),
    ('apoyo temporal dos'),
    ('apoyo temporal tres')
)
insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  search_term_normalized,
  search_result_count,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  'search_no_results',
  now() - ((2 + sequence_number)::text || ' days')::interval,
  session.session_id,
  terms.term,
  0,
  session.language,
  session.device_type,
  '/recursos',
  'preview',
  1,
  jsonb_build_object('demo_seed', 'puente-atx-insights-v1')
from terms
cross join generate_series(1, 3) as sequence_number
join demo_sessions session
  on session.session_number = 1 + (
    (sequence_number * 23 + char_length(terms.term)) % 180
  );

-- Series controladas para comprobar los tres estados de la gráfica en Preview.
-- Se crean para cada combinación de idioma y dispositivo:
-- - resource_saved: creciente;
-- - acciones de contacto: estables y distribuidas entre los cuatro canales;
-- - search_no_results: decreciente, junto con su search_submitted.
-- Cada serie reutiliza una sesión técnica por combinación para no convertir el
-- volumen de eventos ficticios en un crecimiento artificial de sesiones.
insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  search_result_count,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  plan.event_name,
  date_trunc('day', now()) - (day_ago::text || ' days')::interval
    + interval '1 minute'
    + (sequence_number::text || ' seconds')::interval,
  md5('preview-controlled-' || plan.series_name || '-' || variant.language || '-' || variant.device_type)::uuid,
  case when plan.series_name = 'no-results' then 0 else null end,
  variant.language,
  variant.device_type,
  case
    when plan.event_name = 'list_shared' then '/mi-lista'
    when plan.event_name = 'conversation_requested' then '/conversacion'
    else '/recursos'
  end,
  'preview',
  1,
  jsonb_build_object(
    'demo_seed', 'puente-atx-insights-v1',
    'demo_series', plan.series_name
  )
from (values
  ('es', 'mobile'),
  ('es', 'tablet'),
  ('es', 'desktop'),
  ('en', 'mobile'),
  ('en', 'tablet'),
  ('en', 'desktop')
) as variant(language, device_type)
cross join generate_series(0, 29) as day_ago
cross join lateral (values
  ('resource-saves', 'resource_saved', greatest(1, 16 - floor(day_ago / 2.0)::integer)),
  ('contact-actions-call', 'call_clicked', 3),
  ('contact-actions-whatsapp', 'whatsapp_clicked', 2),
  ('contact-actions-website', 'website_clicked', 4),
  ('contact-actions-directions', 'directions_clicked', 1),
  ('supplemental-resource-prints', 'resource_printed', case when day_ago % 2 = 0 then 1 else 0 end),
  ('supplemental-list-shares', 'list_shared', case when day_ago % 3 = 0 then 1 else 0 end),
  ('supplemental-conversations', 'conversation_requested', case when day_ago % 5 = 0 then 1 else 0 end),
  ('no-results', 'search_no_results', greatest(1, 1 + floor(day_ago / 2.0)::integer)),
  ('no-results-search', 'search_submitted', greatest(1, 1 + floor(day_ago / 2.0)::integer))
) as plan(series_name, event_name, event_count)
cross join lateral generate_series(1, plan.event_count) as sequence_number;

-- Base comparable del periodo anterior. Mantiene los porcentajes de los KPI
-- dentro de rangos legibles para Preview, sin cambiar la fórmula del dashboard:
-- recursos guardados cerca de +35% y acciones de contacto cerca de +20%.
insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  plan.event_name,
  date_trunc('day', now()) - ((31 + day_ago)::text || ' days')::interval
    + interval '1 minute'
    + (sequence_number::text || ' seconds')::interval,
  md5('preview-previous-' || plan.series_name || '-' || variant.language || '-' || variant.device_type)::uuid,
  variant.language,
  variant.device_type,
  '/recursos',
  'preview',
  1,
  jsonb_build_object(
    'demo_seed', 'puente-atx-insights-v1',
    'demo_series', plan.series_name
  )
from (values
  ('es', 'mobile'),
  ('es', 'tablet'),
  ('es', 'desktop'),
  ('en', 'mobile'),
  ('en', 'tablet'),
  ('en', 'desktop')
) as variant(language, device_type)
cross join generate_series(0, 29) as day_ago
cross join lateral (values
  ('previous-resource-saves', 'resource_saved', case when day_ago % 10 < 7 then 7 else 6 end),
  ('previous-contact-calls', 'call_clicked', 3),
  ('previous-contact-whatsapp', 'whatsapp_clicked', 2),
  ('previous-contact-website', 'website_clicked', 3),
  ('previous-contact-directions', 'directions_clicked', case when day_ago % 3 = 0 then 1 else 0 end)
) as plan(series_name, event_name, event_count)
cross join lateral generate_series(1, plan.event_count) as sequence_number;

-- Acciones sobre recursos publicados reales, para poblar la tabla de desempeño.
create temporary table demo_resources on commit drop as
select
  r.id,
  r.slug,
  c.slug as category_slug,
  row_number() over (order by r.updated_at desc, r.id)::integer as resource_number
from public.resources r
left join public.categories c on c.id = r.primary_category_id
where r.status = 'published'
order by r.updated_at desc, r.id
limit 10;

with event_plan(event_name, base_count) as (
  values
    ('resource_viewed', 54),
    ('resource_saved', 22),
    ('call_clicked', 10),
    ('whatsapp_clicked', 8),
    ('website_clicked', 13),
    ('directions_clicked', 7),
    ('resource_printed', 5)
)
insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  resource_id,
  category_slug,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  plan.event_name,
  now() - ((1 + ((sequence_number + resource.resource_number) % 28))::text || ' days')::interval,
  session.session_id,
  resource.id,
  resource.category_slug,
  session.language,
  session.device_type,
  '/recursos',
  'preview',
  1,
  jsonb_build_object('demo_seed', 'puente-atx-insights-v1')
from demo_resources resource
cross join event_plan plan
cross join lateral generate_series(
  1,
  greatest(2, plan.base_count - resource.resource_number * 3)
) as sequence_number
join demo_sessions session
  on session.session_number = 1 + (
    (sequence_number * 29 + resource.resource_number * 11) % 180
  );

-- Acciones del periodo anterior para mostrar comparaciones en los KPI.
with event_plan(event_name, base_count) as (
  values
    ('resource_viewed', 40),
    ('resource_saved', 14),
    ('call_clicked', 6),
    ('whatsapp_clicked', 5),
    ('website_clicked', 8),
    ('directions_clicked', 4)
)
insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  resource_id,
  category_slug,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  plan.event_name,
  now() - ((31 + ((sequence_number + resource.resource_number) % 27))::text || ' days')::interval,
  session.session_id,
  resource.id,
  resource.category_slug,
  session.language,
  session.device_type,
  '/recursos',
  'preview',
  1,
  jsonb_build_object('demo_seed', 'puente-atx-insights-v1')
from demo_resources resource
cross join event_plan plan
cross join lateral generate_series(
  1,
  greatest(2, plan.base_count - resource.resource_number * 2)
) as sequence_number
join demo_sessions session
  on session.session_number = 1 + (
    (sequence_number * 37 + resource.resource_number * 7) % 180
  );

-- Acciones generales para completar las métricas del overview.
with event_plan(event_name, event_count) as (
  values
    ('list_shared', 24),
    ('list_printed', 15),
    ('conversation_requested', 12),
    ('shared_list_opened', 18),
    ('resource_removed', 14)
)
insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  plan.event_name,
  now() - ((1 + (sequence_number % 26))::text || ' days')::interval,
  session.session_id,
  session.language,
  session.device_type,
  case
    when plan.event_name in ('list_shared', 'list_printed', 'shared_list_opened') then '/mi-lista'
    when plan.event_name = 'conversation_requested' then '/conversacion'
    else '/recursos'
  end,
  'preview',
  1,
  jsonb_build_object('demo_seed', 'puente-atx-insights-v1')
from event_plan plan
cross join lateral generate_series(1, plan.event_count) as sequence_number
join demo_sessions session
  on session.session_number = 1 + (
    (sequence_number * 31 + char_length(plan.event_name)) % 180
  );

-- Actividad por código postal en los otros nueve condados, para que el mapa
-- "Necesidades por código postal" muestre datos al elegir cada condado: cuatro
-- ZIPs por condado con niveles distintos de actividad (alto, medio y bajo, todos
-- por encima de los umbrales del mapa: 20 búsquedas y 10 sesiones distintas).
-- El periodo anterior recibe volumen proporcional (~1.8 a 1) para que la
-- tendencia de los KPI de búsquedas se mantenga parecida a la del resto del seed.
-- Sin categoría ni término de búsqueda, para no alterar el panel de categorías
-- ni el de búsquedas sin resultados.
create temporary table demo_county_zip_searches (
  zip_key integer primary key,
  county text not null,
  area_code text not null,
  current_searches integer not null,
  previous_searches integer not null
) on commit drop;

insert into demo_county_zip_searches (zip_key, county, area_code, current_searches, previous_searches) values
  (1, 'Williamson', '78664', 70, 39),
  (2, 'Williamson', '78665', 48, 27),
  (3, 'Williamson', '78626', 35, 19),
  (4, 'Williamson', '78628', 28, 16),
  (5, 'Bastrop', '78602', 50, 28),
  (6, 'Bastrop', '78612', 34, 19),
  (7, 'Bastrop', '78621', 25, 14),
  (8, 'Bastrop', '78957', 20, 11),
  (9, 'Hays', '78666', 60, 33),
  (10, 'Hays', '78640', 41, 23),
  (11, 'Hays', '78610', 30, 17),
  (12, 'Hays', '78676', 24, 13),
  (13, 'Caldwell', '78644', 45, 25),
  (14, 'Caldwell', '78648', 31, 17),
  (15, 'Caldwell', '78616', 22, 12),
  (16, 'Caldwell', '78656', 20, 11),
  (17, 'Burnet', '78611', 45, 25),
  (18, 'Burnet', '78654', 31, 17),
  (19, 'Burnet', '78605', 22, 12),
  (20, 'Burnet', '78639', 20, 11),
  (21, 'Lee', '78942', 40, 22),
  (22, 'Lee', '78947', 27, 15),
  (23, 'Lee', '77853', 20, 11),
  (24, 'Lee', '78946', 20, 11),
  (25, 'Fayette', '78945', 45, 25),
  (26, 'Fayette', '78938', 31, 17),
  (27, 'Fayette', '78940', 22, 12),
  (28, 'Fayette', '78941', 20, 11),
  (29, 'Gonzales', '78629', 45, 25),
  (30, 'Gonzales', '78632', 31, 17),
  (31, 'Gonzales', '78140', 22, 12),
  (32, 'Gonzales', '77954', 20, 11),
  (33, 'Guadalupe', '78155', 50, 28),
  (34, 'Guadalupe', '78108', 34, 19),
  (35, 'Guadalupe', '78154', 25, 14),
  (36, 'Guadalupe', '78124', 20, 11);

insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  area_code,
  search_result_count,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  'search_submitted',
  now() - ((1 + ((sequence_number + zip.zip_key) % 27))::text || ' days')::interval
        - ((sequence_number % 13)::text || ' hours')::interval,
  session.session_id,
  zip.area_code,
  3 + (sequence_number % 12),
  session.language,
  session.device_type,
  case when sequence_number % 3 = 0 then '/buscador' else '/recursos' end,
  'preview',
  1,
  jsonb_build_object('demo_seed', 'puente-atx-insights-v1')
from demo_county_zip_searches zip
cross join lateral generate_series(1, zip.current_searches) as sequence_number
join demo_sessions session
  on session.session_number = 1 + (((sequence_number * 7) + (zip.zip_key * 19)) % 180);

insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  area_code,
  search_result_count,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  'search_submitted',
  now() - ((31 + ((sequence_number + zip.zip_key) % 27))::text || ' days')::interval
        - ((sequence_number % 13)::text || ' hours')::interval,
  session.session_id,
  zip.area_code,
  2 + (sequence_number % 10),
  session.language,
  session.device_type,
  '/recursos',
  'preview',
  1,
  jsonb_build_object('demo_seed', 'puente-atx-insights-v1')
from demo_county_zip_searches zip
cross join lateral generate_series(1, zip.previous_searches) as sequence_number
join demo_sessions session
  on session.session_number = 1 + (((sequence_number * 11) + (zip.zip_key * 17)) % 180);

-- Cruces entre condados (panel "Uso entre condados").
-- Cada fila de demo_cross_pairs son N sesiones DISTINTAS que buscaron en el ZIP
-- de un condado (area_code) y contactaron un recurso publicado real ubicado en
-- otro condado. Los pares con 10 o más sesiones se muestran en el heatmap; los
-- de 1 a 9 quedan como "muestra insuficiente", igual que en producción.
-- Requiere la migración 020 (tabla zip_counties y get_insights_cross_county).
create temporary table demo_cross_zips (
  county text primary key,
  zip text not null
) on commit drop;

insert into demo_cross_zips (county, zip) values
  ('Travis', '78701'),
  ('Williamson', '78664'),
  ('Hays', '78666'),
  ('Bastrop', '78602'),
  ('Caldwell', '78644'),
  ('Burnet', '78611'),
  ('Lee', '78942'),
  ('Fayette', '78945'),
  ('Gonzales', '78629'),
  ('Guadalupe', '78155');

create temporary table demo_cross_pairs (
  origin_county text not null,
  resource_county text not null,
  sessions integer not null
) on commit drop;

insert into demo_cross_pairs (origin_county, resource_county, sessions) values
  ('Travis', 'Williamson', 42),
  ('Travis', 'Hays', 35),
  ('Travis', 'Bastrop', 18),
  ('Travis', 'Caldwell', 6),
  ('Travis', 'Burnet', 4),
  ('Travis', 'Lee', 2),
  ('Travis', 'Fayette', 1),
  ('Travis', 'Gonzales', 3),
  ('Travis', 'Guadalupe', 5),
  ('Williamson', 'Travis', 156),
  ('Williamson', 'Hays', 22),
  ('Williamson', 'Bastrop', 9),
  ('Williamson', 'Caldwell', 3),
  ('Williamson', 'Burnet', 31),
  ('Williamson', 'Lee', 2),
  ('Williamson', 'Fayette', 1),
  ('Williamson', 'Guadalupe', 4),
  ('Hays', 'Travis', 98),
  ('Hays', 'Williamson', 27),
  ('Hays', 'Bastrop', 14),
  ('Hays', 'Caldwell', 19),
  ('Hays', 'Burnet', 5),
  ('Hays', 'Lee', 1),
  ('Hays', 'Gonzales', 8),
  ('Hays', 'Guadalupe', 11),
  ('Bastrop', 'Travis', 87),
  ('Bastrop', 'Williamson', 12),
  ('Bastrop', 'Hays', 9),
  ('Bastrop', 'Caldwell', 16),
  ('Bastrop', 'Burnet', 3),
  ('Bastrop', 'Lee', 21),
  ('Bastrop', 'Fayette', 13),
  ('Bastrop', 'Gonzales', 2),
  ('Bastrop', 'Guadalupe', 4),
  ('Caldwell', 'Travis', 64),
  ('Caldwell', 'Williamson', 8),
  ('Caldwell', 'Hays', 29),
  ('Caldwell', 'Bastrop', 11),
  ('Caldwell', 'Burnet', 1),
  ('Caldwell', 'Lee', 3),
  ('Caldwell', 'Fayette', 2),
  ('Caldwell', 'Gonzales', 18),
  ('Caldwell', 'Guadalupe', 22),
  ('Burnet', 'Travis', 45),
  ('Burnet', 'Williamson', 38),
  ('Burnet', 'Hays', 4),
  ('Burnet', 'Bastrop', 2),
  ('Burnet', 'Lee', 1),
  ('Burnet', 'Guadalupe', 1),
  ('Lee', 'Travis', 19),
  ('Lee', 'Williamson', 6),
  ('Lee', 'Hays', 2),
  ('Lee', 'Bastrop', 24),
  ('Lee', 'Caldwell', 4),
  ('Lee', 'Burnet', 1),
  ('Lee', 'Fayette', 17),
  ('Lee', 'Guadalupe', 2),
  ('Fayette', 'Travis', 11),
  ('Fayette', 'Williamson', 2),
  ('Fayette', 'Hays', 1),
  ('Fayette', 'Bastrop', 15),
  ('Fayette', 'Caldwell', 3),
  ('Fayette', 'Lee', 13),
  ('Fayette', 'Gonzales', 5),
  ('Fayette', 'Guadalupe', 9),
  ('Gonzales', 'Travis', 9),
  ('Gonzales', 'Williamson', 1),
  ('Gonzales', 'Hays', 6),
  ('Gonzales', 'Bastrop', 2),
  ('Gonzales', 'Caldwell', 14),
  ('Gonzales', 'Fayette', 3),
  ('Gonzales', 'Guadalupe', 31),
  ('Guadalupe', 'Travis', 13),
  ('Guadalupe', 'Williamson', 3),
  ('Guadalupe', 'Hays', 17),
  ('Guadalupe', 'Bastrop', 1),
  ('Guadalupe', 'Caldwell', 26),
  ('Guadalupe', 'Lee', 2),
  ('Guadalupe', 'Fayette', 4),
  ('Guadalupe', 'Gonzales', 28);

-- Hasta tres recursos publicados reales por condado de destino.
create temporary table demo_cross_resources on commit drop as
select id, category_slug, county_key, pool_number, pool_size
from (
  select
    r.id,
    c.slug as category_slug,
    lower(btrim(regexp_replace(coalesce(r.county, ''), '(^condado de\s+|\s+county$)', '', 'i'))) as county_key,
    row_number() over (
      partition by lower(btrim(regexp_replace(coalesce(r.county, ''), '(^condado de\s+|\s+county$)', '', 'i')))
      order by r.updated_at desc, r.id
    )::integer as pool_number,
    least(3, count(*) over (
      partition by lower(btrim(regexp_replace(coalesce(r.county, ''), '(^condado de\s+|\s+county$)', '', 'i')))
    ))::integer as pool_size
  from public.resources r
  left join public.categories c on c.id = r.primary_category_id
  where r.status = 'published'
) ranked
where pool_number <= 3;

insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  resource_id,
  category_slug,
  area_code,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  case session.n % 4
    when 0 then 'website_clicked'
    when 2 then 'directions_clicked'
    else 'call_clicked'
  end,
  now()
    - ((1 + ((session.n * 7) % 28))::text || ' days')::interval
    - (((session.n * 13) % 24)::text || ' hours')::interval,
  gen_random_uuid(),
  resource.id,
  resource.category_slug,
  origin.zip,
  case when session.n % 4 = 0 then 'en' else 'es' end,
  case
    when session.n % 10 < 6 then 'mobile'
    when session.n % 10 < 8 then 'desktop'
    else 'tablet'
  end,
  case when session.n % 3 = 0 then '/buscador' else '/recursos' end,
  'preview',
  1,
  jsonb_build_object('demo_seed', 'puente-atx-insights-v1')
from demo_cross_pairs pair
join demo_cross_zips origin on origin.county = pair.origin_county
cross join lateral generate_series(1, pair.sessions) as session(n)
join demo_cross_resources resource
  on resource.county_key = lower(pair.resource_county)
 and resource.pool_number = 1 + (session.n % resource.pool_size);

-- ---------------------------------------------------------------------------
-- Historial extendido: días 58 a 179 hacia atrás.
-- Hace que "Últimos 90 días" tenga datos de punta a punta y que su periodo
-- anterior (días 90 a 179) exista para calcular las tendencias.
--   - Periodo actual (días 58 a 89): volumen algo menor que el de los últimos
--     30 días, así que sesiones, búsquedas y guardados suben.
--   - Acciones de contacto: el periodo anterior es algo mayor, así que el KPI
--     de 90 días baja (un ejemplo de tendencia negativa).
--   - Búsquedas sin resultados: más al inicio y menos hoy (gráfica roja, KPI
--     de tasa a la baja).
-- No toca los últimos 30 días.
-- ---------------------------------------------------------------------------
create temporary table demo_category_index on commit drop as
select
  (row_number() over (order by slug) - 1)::integer as idx,
  slug,
  search_term
from demo_categories;

create temporary table demo_no_result_terms (idx integer primary key, term text not null) on commit drop;
insert into demo_no_result_terms values
  (0, 'ayuda para reparar techo'),
  (1, 'guardería nocturna'),
  (2, 'dentista gratis fin de semana'),
  (3, 'clases de computación'),
  (4, 'comida para mascotas');

-- Búsquedas del periodo actual (días 58 a 89): una sesión distinta por búsqueda.
insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  category_slug,
  area_code,
  search_term_normalized,
  search_result_count,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  'search_submitted',
  date_trunc('day', now()) - (day_ago::text || ' days')::interval
    + (((sequence_number * 37 + day_ago * 11) % 1440)::text || ' minutes')::interval,
  md5('preview-extended-current-' || day_ago || '-' || sequence_number)::uuid,
  category.slug,
  (array['78617', '78653', '78660', '78701', '78702', '78703', '78704', '78721', '78723', '78724', '78727', '78729', '78741', '78744', '78745', '78747', '78748', '78749', '78750', '78751', '78752', '78753', '78754', '78757', '78758'])[
    1 + ((sequence_number * 3 + day_ago) % 25)
  ],
  category.search_term,
  3 + ((sequence_number + day_ago) % 18),
  case when sequence_number % 4 = 0 then 'en' else 'es' end,
  case
    when sequence_number % 10 < 6 then 'mobile'
    when sequence_number % 10 < 8 then 'desktop'
    else 'tablet'
  end,
  '/recursos',
  'preview',
  1,
  jsonb_build_object('demo_seed', 'puente-atx-insights-v1', 'demo_series', 'extended-current-searches')
from generate_series(58, 89) as day_ago
cross join lateral generate_series(1, round(20 + (89 - day_ago) * 0.45)::integer) as sequence_number
join demo_category_index category
  on category.idx = (sequence_number + day_ago) % 8;

-- Búsquedas del periodo anterior (días 90 a 179): menos sesiones, pero con dos o
-- tres búsquedas cada una. La primera lleva categoría, con una mezcla distinta a
-- la actual para que haya categorías que suben y otras que bajan; las demás no.
insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  category_slug,
  area_code,
  search_term_normalized,
  search_result_count,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  'search_submitted',
  date_trunc('day', now()) - (day_ago::text || ' days')::interval
    + (((sequence_number * 41 + day_ago * 7 + search_order * 301) % 1440)::text || ' minutes')::interval,
  md5('preview-extended-previous-' || day_ago || '-' || sequence_number)::uuid,
  case when search_order = 1 and sequence_number % 8 <> 0 then category.slug end,
  (array['78617', '78653', '78660', '78701', '78702', '78703', '78704', '78721', '78723', '78724', '78727', '78729', '78741', '78744', '78745', '78747', '78748', '78749', '78750', '78751', '78752', '78753', '78754', '78757', '78758'])[
    1 + ((sequence_number * 5 + day_ago + search_order) % 25)
  ],
  case when search_order = 1 and sequence_number % 8 <> 0 then category.search_term end,
  2 + ((sequence_number + day_ago) % 15),
  case when sequence_number % 4 = 0 then 'en' else 'es' end,
  case
    when sequence_number % 10 < 6 then 'mobile'
    when sequence_number % 10 < 8 then 'desktop'
    else 'tablet'
  end,
  '/recursos',
  'preview',
  1,
  jsonb_build_object('demo_seed', 'puente-atx-insights-v1', 'demo_series', 'extended-previous-searches')
from generate_series(90, 179) as day_ago
cross join lateral generate_series(1, 20 + (day_ago % 7)) as sequence_number
cross join (values (1), (2), (3)) as orders(search_order)
join demo_category_index category
  on category.idx = (array[1,1,1,1,1,0,0,0,0,7,7,7,7,5,5,5,4,4,4,2,2,2,6,6,6,3,3,3])[
    1 + ((sequence_number + day_ago * 3) % 28)
  ]
where search_order < 3 or sequence_number % 2 = 0;

-- Guardados, contactos y búsquedas sin resultados (días 61 a 179), por idioma y
-- dispositivo. Reutilizan una sesión técnica por combinación para no inflar las
-- sesiones activas.
insert into public.analytics_events (
  event_name,
  occurred_at,
  anonymous_session_id,
  search_term_normalized,
  search_result_count,
  language,
  device_type,
  page_path,
  environment,
  schema_version,
  metadata
)
select
  plan.event_name,
  date_trunc('day', now()) - (day_ago::text || ' days')::interval
    + interval '1 minute'
    + (sequence_number::text || ' seconds')::interval,
  md5('preview-extended-' || plan.series_name || '-' || variant.language || '-' || variant.device_type)::uuid,
  case when plan.event_name = 'search_no_results' then term.term end,
  case when plan.event_name = 'search_no_results' then 0 end,
  variant.language,
  variant.device_type,
  '/recursos',
  'preview',
  1,
  jsonb_build_object(
    'demo_seed', 'puente-atx-insights-v1',
    'demo_series', 'extended-' || plan.series_name
  )
from (values
  ('es', 'mobile'),
  ('es', 'tablet'),
  ('es', 'desktop'),
  ('en', 'mobile'),
  ('en', 'tablet'),
  ('en', 'desktop')
) as variant(language, device_type)
cross join generate_series(61, 179) as day_ago
cross join lateral (values
  ('saves', 'resource_saved',
    case when day_ago <= 89 then 3 + floor((89 - day_ago) / 10.0)::integer else 5 end),
  ('contact-call', 'call_clicked', case when day_ago <= 89 then 3 else 4 end),
  ('contact-whatsapp', 'whatsapp_clicked', case when day_ago <= 89 then 2 else 3 end),
  ('contact-website', 'website_clicked', case when day_ago <= 89 then 4 else 5 end),
  ('contact-directions', 'directions_clicked', 1),
  ('no-results', 'search_no_results', case when day_ago <= 89 then 8 else 7 end)
) as plan(series_name, event_name, event_count)
cross join lateral generate_series(1, plan.event_count) as sequence_number
join demo_no_result_terms term
  on term.idx = (sequence_number + day_ago) % 5;

commit;

-- Confirmación visual de las tendencias almacenadas durante los últimos 30 días.
-- Debe incluir al menos una tendencia creciente, una estable y una decreciente.
with days as (
  select
    day::date,
    row_number() over (order by day)::integer as day_number
  from generate_series(
    current_date - interval '29 days',
    current_date,
    interval '1 day'
  ) as day
),
daily as (
  select
    days.day,
    days.day_number,
    count(distinct events.anonymous_session_id)::integer as active_sessions,
    count(*) filter (where events.event_name = 'search_submitted')::integer as searches,
    count(*) filter (where events.event_name = 'resource_saved')::integer as resource_saves,
    count(*) filter (where events.event_name in ('call_clicked', 'whatsapp_clicked', 'website_clicked', 'directions_clicked'))::integer as contact_actions,
    count(*) filter (where events.event_name = 'search_no_results')::integer as no_results
  from days
  left join public.analytics_events events
    on events.occurred_at >= days.day
    and events.occurred_at < days.day + interval '1 day'
    and events.environment = 'preview'
  group by days.day, days.day_number
),
series as (
  select daily.day_number, metric.metric, metric.value
  from daily
  cross join lateral (values
    ('active_sessions', daily.active_sessions),
    ('searches', daily.searches),
    ('resource_saves', daily.resource_saves),
    ('contact_actions', daily.contact_actions),
    ('no_results', daily.no_results)
  ) as metric(metric, value)
),
slopes as (
  select
    metric,
    regr_slope(value, day_number) * 29 as projected_change,
    greatest(0.5, max(value) * 0.03) as threshold
  from series
  group by metric
)
select
  metric,
  round(projected_change::numeric, 2) as projected_change,
  case
    when projected_change > threshold then 'creciente — verde'
    when projected_change < -threshold then 'decreciente — rojo'
    else 'estable — coral'
  end as expected_result
from slopes
order by metric;
