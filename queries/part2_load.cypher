// 0. Індекси — створюємо до завантаження даних
CREATE INDEX user_id IF NOT EXISTS FOR (u:User) ON (u.userId);
CREATE INDEX movie_id IF NOT EXISTS FOR (m:Movie) ON (m.movieId);
CREATE INDEX genre_name IF NOT EXISTS FOR (g:Genre) ON (g.name);

// 1. Користувачі
LOAD CSV WITH HEADERS FROM 'file:///users.csv' AS row
MERGE (u:User {userId: toInteger(row.userId)})
SET u.gender = row.gender,
    u.age = toInteger(row.age),
    u.occupation = toInteger(row.occupation);

// 2. Фільми та жанри
LOAD CSV WITH HEADERS FROM 'file:///movies.csv' AS row
MERGE (m:Movie {movieId: toInteger(row.movieId)})
SET m.title = row.title,
    m.year = toInteger(substring(row.title, size(row.title) - 5, 4))
WITH m, split(row.genres, '|') AS genres
UNWIND genres AS genreName
MERGE (g:Genre {name: genreName})
MERGE (m)-[:HAS_GENRE]->(g);

// 3. Оцінки (батчами через apoc.periodic.iterate)
CALL apoc.periodic.iterate(
  'LOAD CSV WITH HEADERS FROM "file:///ratings.csv" AS row RETURN row',
  'MATCH (u:User {userId: toInteger(row.userId)})
   MATCH (m:Movie {movieId: toInteger(row.movieId)})
   MERGE (u)-[:RATED {rating: toInteger(row.rating), timestamp: toInteger(row.timestamp)}]->(m)',
  {batchSize: 1000, parallel: false}
);

// 4. Перевірка результатів
MATCH (u:User) RETURN count(u) AS users;
MATCH (m:Movie) RETURN count(m) AS movies;
MATCH ()-[r:RATED]->() RETURN count(r) AS ratings;