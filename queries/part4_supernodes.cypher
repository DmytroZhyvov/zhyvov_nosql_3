// Вузли з аномально великою кількістю ребер

// 1a. Топ User-вузлів за кількістю вихідних RATED-зв'язків
MATCH (u:User)-[r:RATED]->()
WITH u, count(r) AS degree
RETURN u.userId AS userId, degree
ORDER BY degree DESC
LIMIT 10;

// 1b. Топ Movie-вузлів за кількістю вхідних RATED-зв'язків
MATCH (m:Movie)<-[r:RATED]-()
WITH m, count(r) AS degree
RETURN m.title AS title, degree
ORDER BY degree DESC
LIMIT 10;

// 1c. Genre-вузли за кількістю вхідних HAS_GENRE-зв'язків
MATCH (g:Genre)<-[h:HAS_GENRE]-()
WITH g, count(h) AS degree
RETURN g.name AS genre, degree
ORDER BY degree DESC;

// 1d. Загальна статистика розподілу степенів вузлів (для порівняння з "нормою")
MATCH (u:User)-[r:RATED]->()
WITH u, count(r) AS degree
RETURN avg(degree) AS avgDegree, min(degree) AS minDegree, max(degree) AS maxDegree,
       percentileCont(degree, 0.5) AS medianDegree,
       percentileCont(degree, 0.95) AS p95Degree;