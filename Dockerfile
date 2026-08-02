FROM golang:1.26-alpine AS builder
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY main.go .
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /aws-get-secret .

FROM scratch
COPY --from=builder /aws-get-secret /aws-get-secret
ENTRYPOINT ["/aws-get-secret"]
