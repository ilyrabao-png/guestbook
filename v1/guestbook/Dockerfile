FROM golang:1.26 AS builder

WORKDIR /app
COPY main.go .
RUN go mod init guestbook && go mod tidy
RUN CGO_ENABLED=0 go build -trimpath -o main main.go

FROM alpine:3.23

COPY --from=builder /app/main /app/guestbook
COPY public/index.html /app/public/index.html
COPY public/script.js /app/public/script.js
COPY public/style.css /app/public/style.css
COPY public/jquery.min.js /app/public/jquery.min.js

WORKDIR /app
EXPOSE 3000
CMD ["./guestbook"]
