#!/bin/bash

# 에러 발생 시 스크립트 중단
set -e

echo "🚀 1. Docker 컨테이너 실행 중..."
docker-compose up -d

echo "⏳ 2. PostgreSQL 서버 초기화 대기 중..."
# Publisher 서버가 연결을 받을 수 있을 때까지 대기
until docker exec pg_publisher pg_isready -U myuser -d mydb > /dev/null 2>&1; do
  echo "  - Publisher 대기 중..."
  sleep 1
done

# Subscriber 서버가 연결을 받을 수 있을 때까지 대기
until docker exec pg_subscriber pg_isready -U myuser -d mydb > /dev/null 2>&1; do
  echo "  - Subscriber 대기 중..."
  sleep 1
done

echo "✅ 모든 DB 서버가 준비되었습니다!"

echo "📦 3. Publisher (마스터) 설정 시작..."
docker exec -i pg_publisher psql -U myuser -d mydb <<EOF
-- 기존에 쓰던 게 있다면 초기화
DROP PUBLICATION IF EXISTS my_pub;
DROP TABLE IF EXISTS users CASCADE;

-- 테이블 및 복제 로그(Publication) 생성
CREATE TABLE users (id INT PRIMARY KEY, name VARCHAR(50), score INT);
CREATE PUBLICATION my_pub FOR TABLE users;
EOF

echo "📥 4. Subscriber (레플리카) 설정 시작..."
docker exec -i pg_subscriber psql -U myuser -d mydb <<EOF
-- 기존에 쓰던 게 있다면 초기화
DROP SUBSCRIPTION IF EXISTS my_sub;
DROP TABLE IF EXISTS users CASCADE;

-- 테이블 생성 및 구독(Subscription) 연결
CREATE TABLE users (id INT PRIMARY KEY, name VARCHAR(50), score INT);
CREATE SUBSCRIPTION my_sub
CONNECTION 'host=postgres_publisher dbname=mydb user=myuser password=mypass'
PUBLICATION my_pub;
EOF

echo "🎉 모든 복제 설정이 완료되었습니다!"
echo "--------------------------------------------------"
echo "💡 테스트 방법:"
echo " 1) Publisher에 데이터 넣기:"
echo "    docker exec -it pg_publisher psql -U myuser -d mydb -c \"INSERT INTO users VALUES (1, 'Jordan', 10);\""
echo " 2) Subscriber에서 확인하기:"
echo "    docker exec -it pg_subscriber psql -U myuser -d mydb -c \"SELECT * FROM users;\""
echo "--------------------------------------------------"