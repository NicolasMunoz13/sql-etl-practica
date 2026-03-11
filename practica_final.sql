-- Enunciado 1
-- 1. Cuántos registros hay en total 
select
	count(*) as total_registros
from flights;

-- 2. Cuántos vuelos distintos hay 
select
	count(distinct unique_identifier) as vuelos_distintos
from flights;

-- 3. Cuántos vuelos tienen más de un registro 
with vuelos_duplicados as (
	select unique_identifier
	from flights
	group by unique_identifier
	having count(*) > 1
)
select
	count(*) as vuelos_multiples_registros
from vuelos_duplicados;


------------------------------------------------------------------------------------------------
------------------------------------------------------------------------------------------------

-- Enunciado 2
-- 1. Qué información cambia de un registro a otro
with info_vuelos as (
	select
		unique_identifier,
		local_departure,
		local_actual_departure,
		local_arrival,
		local_actual_arrival,
		delay_mins,
		arrival_status,
		created_at,
		updated_at
	from flights
	where unique_identifier in (
		'IB-100-20240124-MAD-JFK',
		'AA-102-20241001-JFK-MAD',
		'VY-103-20240819-BCN-PMI'
	)
)
select *
from info_vuelos
order by unique_identifier, updated_at;

-- Lo que cambia:
-- 1. local_actual_departure, local_actual_arrival pasan de Null a tener algun valor
-- 2. delay_mins para de Null a valor real del retraso
-- 3. arrival_status puede cambiar segun el estado del vuelo
-- 4. updated_at siempre crece con cada nueva actualizacion

------------------------------------------------------------------------------------------------
------------------------------------------------------------------------------------------------

-- Enunciado 3
-- 1. La información de created_at debe ser única para cada vuelo aunque tenga más de un registro. 
with created_por_vuelo as (
	select
		unique_identifier,
		count(distinct created_at) as distintos_created_at
	from flights
	group by unique_identifier
)
select *
from created_por_vuelo
where distintos_created_at > 1;

-- 2. La información de updated_at deber ser igual o más que la información de  created_at, lo que nos indica coherencia y consistencia 
select 
	count(*) as registros_incoherentes
from flights
where updated_at < created_at;

------------------------------------------------------------------------------------------------
------------------------------------------------------------------------------------------------


-- Enunciado 4
with base as(
	select
		*,
		row_number() over(partition by unique_identifier order by updated_at desc) as rn
	from flights
)
select *
from base
where rn = 1;

------------------------------------------------------------------------------------------------
------------------------------------------------------------------------------------------------


-- Enunciado 5
with base as (
	select
		*,
		row_number() over(partition by unique_identifier order by updated_at desc) as rn
	from flights
), ultimo_snapshot as (
	select *
	from base 
	where rn = 1
)
select
	unique_identifier,
	airline_code,
	departure_airport,
	arrival_airport,
	-- campos originales
	local_departure,
	local_actual_departure,
	-- campos reconstruidos
	coalesce(local_departure, created_at) as effective_local_departure,
	coalesce(local_actual_departure, local_departure, created_at) as effective_local_actual_departure,
	-- extra: logica para campos de llegada
	local_arrival,
	local_actual_arrival,
	coalesce(local_arrival, created_at) as effective_local_arrival,
	coalesce(local_actual_arrival, local_arrival, created_at) as effective_local_actual_arrival
	from ultimo_snapshot;

------------------------------------------------------------------------------------------------
------------------------------------------------------------------------------------------------

	
-- Enunciado 6
-- 1. Qué estados de vuelo existen 
with base as (
	select
		*,
		row_number() over(partition by unique_identifier order by updated_at desc) as rn
	from flights
),
ultimo_snapshot as (
	select * 
	from base 
	where rn = 1
)
select distinct arrival_status
from ultimo_snapshot
order by 1;

-- 2. Cuántos vuelos hay por cada estado 
with base as (
	select
		*,
		row_number() over(partition by unique_identifier order by updated_at desc) as rn
	from flights
),
ultimo_snapshot as (
	select * 
	from base 
	where rn = 1
)
select
	arrival_status,
	count(*) as total_vuelos
from ultimo_snapshot
group by 1
order by 2 desc;

-- Siglas de cada estado
-- CX = Cancelled (Cancelado)
-- DY = Delayed (Retrasado)
-- EY = Early (Llego antes de los previsto)
-- NS = No show (No operado)
-- OT = On Time (A tiempo)

------------------------------------------------------------------------------------------------
------------------------------------------------------------------------------------------------


-- Enunciado 7
-- 1. De qué país despegan los vuelos
with base as (
	select
		*,
		row_number() over(partition by unique_identifier order by updated_at desc) as rn
	from flights
),
ultimo_snapshot as (
	select * 
	from base 
	where rn = 1
)
select distinct coalesce(ap.country, 'Pais desconocido') as pais_salida
from ultimo_snapshot as us
left join airports as ap
	on us.departure_airport = ap.airport_code
order by 1;

-- 2. Cuántos vuelos despegan por país
with base as (
	select
		*,
		row_number() over(partition by unique_identifier order by updated_at desc) as rn
	from flights
),
ultimo_snapshot as (
	select * 
	from base 
	where rn = 1
)
select
	ap.country as pais_salida,
	count(*) as total_vuelos
from ultimo_snapshot as us
left join airports as ap
	on us.departure_airport = ap.airport_code
group by 1
order by 2 desc;
------------------------------------------------------------------------------------------------
------------------------------------------------------------------------------------------------


-- Enunciado 8
-- 1. Cuál es el delay medio por país 
with base as (
	select
		*,
		row_number() over(partition by unique_identifier order by updated_at desc) as rn
	from flights
),
ultimo_snapshot as (
	select * 
	from base 
	where rn = 1
)
select
	ap.country as pais_salida,
	round(avg(us.delay_mins)::numeric, 1) as delay_medio_mins
from ultimo_snapshot as us
left join airports as ap
	on us.departure_airport = ap.airport_code
group by 1
order by 2 desc;

-- 2. Cuál es la distribución de estados de vuelos por país
with base as (
	select
		*,
		row_number() over(partition by unique_identifier order by updated_at desc) as rn
	from flights
),
ultimo_snapshot as (
	select * 
	from base 
	where rn = 1
)
select
	ap.country as pais_salida,
	us.arrival_status,
	count(*) as total_vuelos
from ultimo_snapshot as us
left join airports as ap
	on us.departure_airport = ap.airport_code
group by 1, 2
order by 3 desc;

-- Extra en fichero adicional

------------------------------------------------------------------------------------------------
------------------------------------------------------------------------------------------------


-- Enunciado 9
with base as (
	select
		*,
		row_number() over(partition by unique_identifier order by updated_at desc) as rn
	from flights
),
ultimo_snapshot as (
	select * 
	from base 
	where rn = 1
),
con_epoca as (
	select
		us.*,
		ap.country as pais_salida,
		case
			when extract(month from coalesce(us.local_departure, us.created_at)) in (12, 1, 2) then 'Invierno'
			when extract(month from coalesce(us.local_departure, us.created_at)) in (3, 4, 5)  then 'Primavera'
			when extract(month from coalesce(us.local_departure, us.created_at)) in (6, 7, 8)  then 'Verano'
			when extract(month from coalesce(us.local_departure, us.created_at)) in (9, 10, 11) then 'Otoño'
		end as estacion
	from ultimo_snapshot as us
	left join airports as ap
		on us.departure_airport = ap.airport_code
)
select
	pais_salida,
	estacion,
	round(avg(delay_mins)::numeric, 1) as delay_medio_mins,
	count(*) as total_vuelos
from con_epoca
group by 1, 2
order by 1, 2;

------------------------------------------------------------------------------------------------
------------------------------------------------------------------------------------------------


-- Enunciado 10
with base as (
	select
		unique_identifier,
		departure_airport,
		updated_at,
		lag(updated_at) over(partition by unique_identifier order by updated_at) as prev_updated_at
	from flights
),
diff as (
	select
		unique_identifier,
		departure_airport,
		updated_at,
		prev_updated_at,
		extract(day from (updated_at - prev_updated_at)) * 24
			+ extract(hour from (updated_at - prev_updated_at)) as horas_entre_actualizaciones
	from base
	where prev_updated_at is not null
)
select
	departure_airport,
	round(avg(horas_entre_actualizaciones)::numeric, 1) as frecuencia_media_horas
from diff
group by 1
order by 2;
	
------------------------------------------------------------------------------------------------
------------------------------------------------------------------------------------------------


-- Enunciado 11
-- 1. Crea un flag is_consistent. 
with base as (
	select
		*,
		row_number() over(partition by unique_identifier order by updated_at desc) as rn
	from flights
),
ultimo_snapshot as (
	select * 
	from base 
	where rn = 1
),
consistency_check as (
	select
		unique_identifier,
		airline_code,
		departure_airport,
		arrival_airport,
		split_part(unique_identifier, '-', 1) as uid_airline,
		split_part(unique_identifier, '-', 3) as uid_fecha,
		split_part(unique_identifier, '-', 4) as uid_departure,
		split_part(unique_identifier, '-', 5) as uid_arrival,
		to_char(coalesce(local_departure, created_at), 'YYYYMMDD') as fecha_real,
		
		case
			when split_part(unique_identifier, '-', 1) = airline_code
			 and split_part(unique_identifier, '-', 4) = departure_airport
			 and split_part(unique_identifier, '-', 5) = arrival_airport
			 and split_part(unique_identifier, '-', 3) = to_char(coalesce(local_departure, created_at), 'YYYYMMDD')
			then true
			else false
		end as is_consistent
	from ultimo_snapshot
)
select
	unique_identifier,
	airline_code,
	departure_airport,
	arrival_airport,
	uid_airline,
	uid_departure,
	uid_arrival,
	is_consistent
from consistency_check
order by is_consistent, unique_identifier;

-- 2. Calcula cuántos vuelos no son consistentes.
with base as (
	select
		*,
		row_number() over(partition by unique_identifier order by updated_at desc) as rn
	from flights
),
ultimo_snapshot as (
	select * 
	from base 
	where rn = 1
),
consistency_check as (
	select
		unique_identifier,
		airline_code,
		case
			when split_part(unique_identifier, '-', 1) = airline_code
			 and split_part(unique_identifier, '-', 4) = departure_airport
			 and split_part(unique_identifier, '-', 5) = arrival_airport
			 and split_part(unique_identifier, '-', 3) = to_char(coalesce(local_departure, created_at), 'YYYYMMDD')
			then true
			else false
		end as is_consistent
	from ultimo_snapshot
)
select 
	count(*) as vuelos_no_consistentes
from consistency_check
where is_consistent = false;

-- 3. Usando la tabla airlines, muestra el nombre de la aerolínea y cuántos vuelos no consistentes tiene
with base as (
	select
		*,
		row_number() over(partition by unique_identifier order by updated_at desc) as rn
	from flights
),
ultimo_snapshot as (
	select * 
	from base 
	where rn = 1
),
consistency_check as (
	select
		unique_identifier,
		airline_code,
		case
			when split_part(unique_identifier, '-', 1) = airline_code
			 and split_part(unique_identifier, '-', 4) = departure_airport
			 and split_part(unique_identifier, '-', 5) = arrival_airport
			 and split_part(unique_identifier, '-', 3) = to_char(coalesce(local_departure, created_at), 'YYYYMMDD')
			then true
			else false
		end as is_consistent
	from ultimo_snapshot
)
select
	al.name as aerolinea,
	count(*) as vuelos_no_consistentes
from consistency_check as cc
inner join airlines as al
	on cc.airline_code = al.airline_code
where cc.is_consistent = false
group by 1
order by 2 desc;