// Запит 1. Фільми жанру "Thriller" із середнім рейтингом вище 4.0
MATCH (m:Movie)-[:HAS_GENRE]->(g:Genre {name: "Thriller"})
MATCH (u:User)-[r:RATED]->(m)
WITH m, avg(r.rating) AS avgRating, count(r) AS ratingsCount
WHERE avgRating > 4.0
RETURN m.title AS title, avgRating, ratingsCount
ORDER BY avgRating DESC;

// Запит 2. Користувачі, які поставили оцінку 5 більш ніж 50 фільмам
MATCH (u:User)-[r:RATED]->(:Movie)
WHERE r.rating = 5
WITH u, count(r) AS fiveStarCount
WHERE fiveStarCount > 50
RETURN u.userId AS userId, fiveStarCount
ORDER BY fiveStarCount DESC;

// Запит 3. Фільми, які обидва користувачі (userId=1 і userId=2) оцінили високо (≥4)
MATCH (u1:User {userId: 1})-[r1:RATED]->(m:Movie)<-[r2:RATED]-(u2:User {userId: 2})
WHERE r1.rating >= 4 AND r2.rating >= 4
RETURN m.title AS title, r1.rating AS user1Rating, r2.rating AS user2Rating;

// Запит 4. Жанри зі стабільно високими оцінками — середній рейтинг і кількість оцінок
MATCH (g:Genre)<-[:HAS_GENRE]-(m:Movie)<-[r:RATED]-(:User)
WITH g, avg(r.rating) AS avgRating, count(r) AS ratingsCount
WHERE ratingsCount >= 1000
RETURN g.name AS genre, avgRating, ratingsCount
ORDER BY avgRating DESC;

// Запит 5. Рекомендація "користувачі зі схожими смаками також дивилися"
// для заданого користувача
MATCH (target:User {userId: 1})-[r1:RATED]->(seen:Movie)<-[r2:RATED]-(similar:User)
WHERE r1.rating >= 4 AND r2.rating >= 4 AND target <> similar
WITH target, similar, count(seen) AS commonMovies
WHERE commonMovies >= 5
MATCH (similar)-[r3:RATED]->(rec:Movie)
WHERE r3.rating >= 4
  AND NOT EXISTS {
    MATCH (target)-[:RATED]->(rec)
  }
RETURN rec.title AS recommendedMovie,
       avg(r3.rating) AS avgRating,
       count(DISTINCT similar) AS recommendedBy
ORDER BY recommendedBy DESC, avgRating DESC
LIMIT 10;

// Запит 6. Найкоротший ланцюжок зв'язку між двома користувачами через спільні фільми
MATCH path = shortestPath(
  (u1:User {userId: 1})-[:RATED*]-(u2:User {userId: 10})
)
RETURN path, length(path) AS pathLength;