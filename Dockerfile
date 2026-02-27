#build stage
FROM golang:1.24.2-alpine3.21 AS builder
WORKDIR /app
COPY . .
RUN go build -o main main.go
RUN apk add curl
RUN curl -L https://github.com/golang-migrate/migrate/releases/download/v4.18.2/migrate.linux-amd64.tar.gz | tar xvz


#run stage
FROM alpine:3.21
WORKDIR /app
COPY --from=builder /app/main .
COPY --from=builder /app/migrate .
COPY app.env .
COPY start.sh .
COPY wait-for.sh .
RUN chmod +x /app/wait-for.sh /app/start.sh
COPY db/migration ./db/migration
COPY static ./static

RUN apk add --no-cache python3 py3-pip py3-psycopg2
RUN pip3 install python-dotenv --break-system-packages requests meilisearch
COPY seed_data.py .
COPY MM-Food-100K_r2.csv .

RUN sed -i 's/\r$//' start.sh && \
    chmod +x start.sh

EXPOSE 8080
CMD [ "/app/main" ]
ENTRYPOINT [ "/app/start.sh" ]
