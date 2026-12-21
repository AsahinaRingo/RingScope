-- Run on a RingScope.sqlite export using sqlite3 -readonly.
-- Day boundaries follow the timezone of the computer running the query.
-- No observations means no row. The original event ticks are unchanged.
WITH series(code, name, units, is_total) AS (
    VALUES (1,'Heart rate','bpm',0), (2,'Motion','seconds',1),
           (4,'Exercise intensity','raw',0),
           (5,'Exercise traces','packets',1), (6,'Ring temperature','C',0),
           (7,'Bedtime windows','minutes',1), (8,'Sleep period HR','bpm',0),
           (9,'Breathing rate','breaths/min',0), (10,'HRV','ms',0),
           (11,'Activity','estimated MET',0), (13,'Sleep movement','counts',0),
           (14,'Oxygen','percent',0), (15,'Sensor records','events',1),
           (16,'Feature markers','events',1), (17,'Estimated steps','steps',1)
), optical_starts AS (
    -- Count the start once even for recordings spanning local midnight.
    SELECT DISTINCT r.tick FROM records r WHERE r.tag=129 AND NOT EXISTS (
        SELECT 1 FROM records p WHERE p.tag=129 AND p.tick<r.tick AND p.tick>r.tick-20
    )
), daily AS (
    SELECT date(m.origin + p.tick / 10.0, 'unixepoch', 'localtime') AS day,
           s.name, s.units, sum(p.n) AS observations,
           CASE WHEN s.is_total THEN 'total' ELSE 'mean' END AS aggregation,
           CASE WHEN s.is_total THEN sum(p.total) ELSE sum(p.total) / sum(p.n) END AS result,
           CASE WHEN NOT s.is_total THEN min(p.low) END AS low,
           CASE WHEN NOT s.is_total THEN max(p.high) END AS high
    FROM points p JOIN series s ON s.code = p.channel CROSS JOIN mapping m
    GROUP BY day, s.code
    UNION ALL
    SELECT date(observed,'unixepoch','localtime') AS day, 'Battery', 'percent',
           count(level), 'mean', avg(level), min(level), max(level)
    FROM polls WHERE level IS NOT NULL GROUP BY day
    UNION ALL
    SELECT date(observed,'unixepoch','localtime') AS day, 'Workout HR observed', 'bpm',
           count(*), 'mean', avg(bpm), min(bpm), max(bpm)
    FROM readings WHERE feature=3 GROUP BY day
    UNION ALL
    SELECT date(m.origin + o.tick / 10.0,'unixepoch','localtime') AS day, 'Optical recordings', 'recordings',
           count(*), 'total', count(*), NULL, NULL
    FROM optical_starts o CROSS JOIN mapping m GROUP BY day
)
SELECT day, name, units, observations, aggregation, round(result, 2) AS value, low, high
FROM daily ORDER BY day, name;
