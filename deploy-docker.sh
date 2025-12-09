#!/bin/bash

# Script para fazer deploy do Lambda com Selenium usando Docker
# Autor: Patrick Reis
# Data: 2025-12-09

set -e

echo "=========================================="
echo "Deploy Lambda Selenium via Docker"
echo "=========================================="

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

# Configurações
AWS_REGION="us-east-1"
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
ECR_REPO_NAME="selenium-lambda"
FUNCTION_NAME="selenium-scraper-docker"
IMAGE_TAG="latest"

echo -e "${YELLOW}Configurações:${NC}"
echo "AWS Account: ${AWS_ACCOUNT_ID}"
echo "Region: ${AWS_REGION}"
echo "ECR Repo: ${ECR_REPO_NAME}"
echo "Function: ${FUNCTION_NAME}"
echo ""

echo -e "${YELLOW}[1/7] Criando repositório ECR (se não existir)...${NC}"
aws ecr describe-repositories --repository-names ${ECR_REPO_NAME} --region ${AWS_REGION} 2>/dev/null || \
aws ecr create-repository \
    --repository-name ${ECR_REPO_NAME} \
    --region ${AWS_REGION} \
    --image-scanning-configuration scanOnPush=true

ECR_URI="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${ECR_REPO_NAME}"
echo -e "${GREEN}✓ ECR Repository: ${ECR_URI}${NC}"

echo -e "${YELLOW}[2/7] Fazendo login no ECR...${NC}"
aws ecr get-login-password --region ${AWS_REGION} | \
    docker login --username AWS --password-stdin ${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com

echo -e "${YELLOW}[3/6] Buildando imagem Docker...${NC}"
docker build --platform linux/amd64 -t ${ECR_REPO_NAME}:${IMAGE_TAG} .

echo -e "${YELLOW}[4/6] Taggeando imagem...${NC}"
docker tag ${ECR_REPO_NAME}:${IMAGE_TAG} ${ECR_URI}:${IMAGE_TAG}

echo -e "${YELLOW}[5/6] Fazendo push para ECR...${NC}"
docker push ${ECR_URI}:${IMAGE_TAG}

echo -e "${YELLOW}[6/6] Criando/Atualizando função Lambda...${NC}"

# Verificar se função existe
if aws lambda get-function --function-name ${FUNCTION_NAME} --region ${AWS_REGION} 2>/dev/null; then
    echo "Atualizando função existente..."
    aws lambda update-function-code \
        --function-name ${FUNCTION_NAME} \
        --image-uri ${ECR_URI}:${IMAGE_TAG} \
        --region ${AWS_REGION}
else
    echo "Criando nova função..."
    
    # Criar role (se não existir)
    ROLE_NAME="${FUNCTION_NAME}-role"
    ROLE_ARN=$(aws iam get-role --role-name ${ROLE_NAME} --query 'Role.Arn' --output text 2>/dev/null || echo "")
    
    if [ -z "$ROLE_ARN" ]; then
        echo "Criando IAM Role..."
        aws iam create-role \
            --role-name ${ROLE_NAME} \
            --assume-role-policy-document '{
                "Version": "2012-10-17",
                "Statement": [{
                    "Effect": "Allow",
                    "Principal": {"Service": "lambda.amazonaws.com"},
                    "Action": "sts:AssumeRole"
                }]
            }'
        
        aws iam attach-role-policy \
            --role-name ${ROLE_NAME} \
            --policy-arn arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole
        
        # Aguardar role ser criada
        sleep 10
        
        ROLE_ARN=$(aws iam get-role --role-name ${ROLE_NAME} --query 'Role.Arn' --output text)
    fi
    
    aws lambda create-function \
        --function-name ${FUNCTION_NAME} \
        --package-type Image \
        --code ImageUri=${ECR_URI}:${IMAGE_TAG} \
        --role ${ROLE_ARN} \
        --timeout 120 \
        --memory-size 1536 \
        --architectures x86_64 \
        --region ${AWS_REGION}
fi

echo ""
echo -e "${GREEN}=========================================="
echo "✓ Deploy concluído com sucesso!"
echo "==========================================${NC}"
echo ""
echo "Função Lambda: ${FUNCTION_NAME}"
echo "Imagem: ${ECR_URI}:${IMAGE_TAG}"
echo ""
echo -e "${YELLOW}Testar a função:${NC}"
echo ""
echo "aws lambda invoke \\"
echo "  --function-name ${FUNCTION_NAME} \\"
echo "  --payload '{\"url\":\"https://example.com\",\"action\":\"get_title\"}' \\"
echo "  --region ${AWS_REGION} \\"
echo "  response.json"
echo ""
echo "cat response.json | jq ."
echo ""
echo -e "${GREEN}Pronto! 🚀${NC}"
