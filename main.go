package main

import (
	"context"
	"encoding/json"
	"flag"
	"fmt"
	"os"
	"strings"

	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/service/secretsmanager"
)

func fatal(format string, args ...any) {
	fmt.Fprintf(os.Stderr, "aws-get-secret: "+format+"\n", args...)
	os.Exit(1)
}

func escapeValue(s string) string {
	return strings.ReplaceAll(s, "'", `'\''`)
}

func main() {
	secretName := flag.String("secret-name", "", "Name or ARN of the secret (required)")
	region := flag.String("region", "", "AWS region (required)")
	format := flag.String("format", "", "Output format: export, env, json (required)")
	flag.Parse()

	if *secretName == "" {
		fatal("--secret-name is required")
	}
	if *region == "" {
		fatal("--region is required")
	}
	switch *format {
	case "export", "env", "json":
	case "":
		fatal("--format is required (export, env, json)")
	default:
		fatal("--format must be one of: export, env, json")
	}

	ctx := context.Background()

	cfg, err := config.LoadDefaultConfig(ctx, config.WithRegion(*region))
	if err != nil {
		fatal("failed to load AWS config: %v", err)
	}

	client := secretsmanager.NewFromConfig(cfg)

	result, err := client.GetSecretValue(ctx, &secretsmanager.GetSecretValueInput{
		SecretId: secretName,
	})
	if err != nil {
		fatal("failed to get secret: %v", err)
	}

	if result.SecretString == nil {
		fatal("secret is a binary secret, only JSON string secrets are supported")
	}

	var data map[string]any
	if err := json.Unmarshal([]byte(*result.SecretString), &data); err != nil {
		fatal("secret value is not a JSON object: %v", err)
	}

	if *format == "json" {
		out, err := json.MarshalIndent(data, "", "  ")
		if err != nil {
			fatal("failed to marshal JSON: %v", err)
		}
		fmt.Println(string(out))
		return
	}

	for key, val := range data {
		str, ok := val.(string)
		if !ok {
			fatal("value for key %q is not a string (got %T); only flat JSON objects with string values are supported", key, val)
		}
		switch *format {
		case "export":
			fmt.Printf("export %s='%s'\n", key, escapeValue(str))
		case "env":
			fmt.Printf("%s='%s'\n", key, escapeValue(str))
		}
	}
}
