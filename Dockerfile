# build stage
FROM golang:1.26.2-alpine3.22 AS builder
WORKDIR /app

RUN apk add --no-cache curl

COPY go.mod go.sum ./
RUN go mod download

COPY . .
RUN go build -o main main.go
RUN curl -L https://github.com/golang-migrate/migrate/releases/download/v4.18.2/migrate.linux-amd64.tar.gz | tar xvz


# run stage
FROM alpine:3.21
WORKDIR /app

RUN apk add --no-cache python3 py3-pip py3-psycopg2 curl tzdata
RUN pip3 install python-dotenv --break-system-packages requests meilisearch

COPY --from=builder /app/main /app/main
COPY --from=builder /app/migrate /app/migrate
COPY start.sh wait-for.sh seed_data.py MM-Food-100K_r2.csv /app/
COPY db/migration /app/db/migration
COPY db/seed /app/db/seed
COPY static /app/static

RUN sed -i 's/\r$//' /app/start.sh && \
    chmod +x /app/start.sh /app/wait-for.sh

EXPOSE 8080
CMD [ "/app/main" ]
ENTRYPOINT [ "/app/start.sh" ]
