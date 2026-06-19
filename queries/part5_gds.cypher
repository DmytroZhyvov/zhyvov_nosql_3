// Крок 1: матеріалізуємо ребра фільм-фільм через спільних користувачів
MATCH (m1:Movie)<-[r1:RATED]-(u:User)-[r2:RATED]->(m2:Movie)
WHERE r1.rating >= 4 AND r2.rating >= 4 AND id(m1) < id(m2)
WITH m1, m2, count(u) AS weight
WHERE size([(m1)<-[:RATED]-() | 1]) > 20
  AND size([(m2)<-[:RATED]-() | 1]) > 20
WITH m1, m2, weight
ORDER BY weight DESC
LIMIT 50000
MERGE (m1)-[co:CO_RATED]-(m2)
SET co.weight = weight;

// Крок 2: створюємо проєкцію на основі матеріалізованих ребер
CALL gds.graph.project(
  'movieGraph',
  'Movie',
  { CO_RATED: { orientation: 'UNDIRECTED', properties: 'weight' } }
)
YIELD graphName, nodeCount, relationshipCount;

// Крок 3: запускаємо PageRank на проєкції 'movieGraph'
CALL gds.pageRank.stream('movieGraph', {
  relationshipWeightProperty: 'weight',
  maxIterations: 20,
  dampingFactor: 0.85
})
YIELD nodeId, score
WITH gds.util.asNode(nodeId) AS movie, score
RETURN movie.title AS title, score
ORDER BY score DESC
LIMIT 20;

// Крок 4: видаляємо проєкцію та тимчасові ребра
CALL gds.graph.drop('movieGraph');
MATCH ()-[co:CO_RATED]-() DELETE co;


// Частина 5.2 — Виявлення спільнот (Louvain)

// Крок 1: матеріалізуємо ребра користувач-користувач через спільні фільми
MATCH (m:Movie)
WHERE size([(m)<-[:RATED]-() | 1]) > 20
WITH m
MATCH (u1:User)-[r1:RATED]->(m)<-[r2:RATED]-(u2:User)
WHERE r1.rating >= 4 AND r2.rating >= 4 AND id(u1) < id(u2)
WITH u1, u2, count(m) AS weight
WHERE weight >= 5
WITH u1, u2, weight
ORDER BY weight DESC
LIMIT 50000
MERGE (u1)-[sim:SIMILAR]-(u2)
SET sim.weight = weight;

// Крок 2: створюємо проєкцію
CALL gds.graph.project(
  'userSimilarity',
  'User',
  { SIMILAR: { orientation: 'UNDIRECTED', properties: 'weight' } }
)
YIELD graphName, nodeCount, relationshipCount;

// Крок 3: запускаємо Louvain і записуємо ID спільноти назад у вузли User
CALL gds.louvain.write('userSimilarity', {
  relationshipWeightProperty: 'weight',
  writeProperty: 'community'
})
YIELD communityCount, modularity, modularities;

// Крок 3a: 10 найбільших спільнот за кількістю користувачів
MATCH (u:User)
WITH u.community AS community, count(u) AS usersCount
RETURN community, usersCount
ORDER BY usersCount DESC
LIMIT 10;

// Крок 3b: топ-3 жанри для кожної з 10 найбільших спільнот
// (на основі фільмів, оцінених користувачами спільноти на >=4)
MATCH (u:User)
WITH u.community AS community, count(u) AS usersCount
ORDER BY usersCount DESC
LIMIT 10
WITH collect(community) AS topCommunities

MATCH (u:User)-[r:RATED]->(m:Movie)-[:HAS_GENRE]->(g:Genre)
WHERE u.community IN topCommunities AND r.rating >= 4
WITH u.community AS community, g.name AS genre, count(*) AS genreCount
ORDER BY community, genreCount DESC
WITH community, collect({genre: genre, count: genreCount}) AS genreList
RETURN community, genreList[0..3] AS top3Genres
ORDER BY community;

// Крок 4: видаляємо допоміжну властивість community з User
MATCH (u:User) REMOVE u.community;

// Крок 5: видаляємо проєкцію та тимчасові ребра
CALL apoc.periodic.iterate(
  "MATCH ()-[sim:SIMILAR]-() RETURN sim",
  "DELETE sim",
  { batchSize: 10000, parallel: false }
)
YIELD batches, total, committedOperations, failedOperations;


// Частина 5.3 — Найкоротший шлях між користувачами (Dijkstra)

// Крок 1: матеріалізуємо ребра користувач-користувач батчами (як у 5.2)
CALL apoc.periodic.iterate(
  "MATCH (u1:User) RETURN u1",
  "MATCH (u1)-[r1:RATED]->(m:Movie)<-[r2:RATED]-(u2:User)
   WHERE r1.rating >= 4 AND r2.rating >= 4 AND id(u1) < id(u2)
     AND size([(m)<-[:RATED]-() | 1]) > 20
   WITH u1, u2, count(m) AS weight
   WHERE weight >= 5
   MERGE (u1)-[sim:SIMILAR]-(u2)
   SET sim.weight = weight",
  { batchSize: 50, parallel: false }
)
YIELD batches, total, committedOperations, failedOperations;

// Крок 2: створюємо проєкцію
CALL gds.graph.project(
  'userGraph',
  'User',
  { SIMILAR: { orientation: 'UNDIRECTED', properties: 'weight' } }
)
YIELD graphName, nodeCount, relationshipCount;

// Крок 3: Dijkstra для кількох пар користувачів
// Пара 1: userId 1 та userId 10
MATCH (source:User {userId: 1}), (target:User {userId: 10})
CALL gds.shortestPath.dijkstra.stream('userGraph', {
  sourceNode: source,
  targetNode: target,
  relationshipWeightProperty: 'weight'
})
YIELD totalCost, nodeIds, path
RETURN
  [nodeId IN nodeIds | gds.util.asNode(nodeId).userId] AS userPath,
  size(nodeIds) - 1 AS hops,
  totalCost;

// Пара 2: userId 1 та userId 100
MATCH (source:User {userId: 1}), (target:User {userId: 100})
CALL gds.shortestPath.dijkstra.stream('userGraph', {
  sourceNode: source,
  targetNode: target,
  relationshipWeightProperty: 'weight'
})
YIELD totalCost, nodeIds, path
RETURN
  [nodeId IN nodeIds | gds.util.asNode(nodeId).userId] AS userPath,
  size(nodeIds) - 1 AS hops,
  totalCost;

// Пара 3: userId 5 та userId 5000
MATCH (source:User {userId: 5}), (target:User {userId: 5000})
CALL gds.shortestPath.dijkstra.stream('userGraph', {
  sourceNode: source,
  targetNode: target,
  relationshipWeightProperty: 'weight'
})
YIELD totalCost, nodeIds, path
RETURN
  [nodeId IN nodeIds | gds.util.asNode(nodeId).userId] AS userPath,
  size(nodeIds) - 1 AS hops,
  totalCost;

// Пара 4: userId 2000 та userId 6000
MATCH (source:User {userId: 2000}), (target:User {userId: 6000})
CALL gds.shortestPath.dijkstra.stream('userGraph', {
  sourceNode: source,
  targetNode: target,
  relationshipWeightProperty: 'weight'
})
YIELD totalCost, nodeIds, path
RETURN
  [nodeId IN nodeIds | gds.util.asNode(nodeId).userId] AS userPath,
  size(nodeIds) - 1 AS hops,
  totalCost;

// Крок 4: видаляємо проєкцію та тимчасові ребра батчами
CALL gds.graph.drop('userGraph');

CALL apoc.periodic.iterate(
  "MATCH ()-[sim:SIMILAR]-() RETURN sim",
  "DELETE sim",
  { batchSize: 10000, parallel: false }
)
YIELD batches, total, committedOperations, failedOperations;