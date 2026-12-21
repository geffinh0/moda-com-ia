# Implantação

**Nada foi implantado publicamente.** Este documento descreve o caminho recomendado; executar exige aprovação (custos, DNS, domínio, dados reais).

## Topologia mínima recomendada (VPS existente)

```
Internet ──HTTPS──▶ Caddy/Nginx (TLS) ──▶ API (uvicorn, 2–4 workers) ──▶ PostgreSQL 16
                                            │
                                            └──▶ Qwen (llama.cpp/vLLM) em 127.0.0.1 — nunca exposto
```

- O endpoint do Qwen escuta só em `127.0.0.1` (ou rede privada) com chave; o app nunca o vê.
- PostgreSQL sem porta pública.

## Variáveis

Copie `.env.example`. Em produção (`ENVIRONMENT=production`) a API **recusa iniciar** se `JWT_SECRET`/`STORAGE_SIGNING_SECRET` forem o placeholder de desenvolvimento ou se o papel do banco ignorar RLS. Defina `CORS_ORIGINS` com o domínio do app web (apps nativos não usam CORS), `PUBLIC_BASE_URL`, `WEATHER_PROVIDER=met_norway` e `WEATHER_USER_AGENT` com contato real.

## Banco

```sql
CREATE ROLE stylist LOGIN PASSWORD '<forte>' NOSUPERUSER NOBYPASSRLS NOCREATEROLE NOCREATEDB;
CREATE DATABASE stylist OWNER stylist;
```

```bash
cd backend && alembic upgrade head
```

Backups: `pg_dump -Fc` diário com retenção de 30 dias, cópia fora da VPS e criptografada; teste de restauração mensal. A exclusão de conta não alcança backups antigos — a política de privacidade deve informar o prazo de expiração dos backups.

## Docker Compose (exemplo, não executado neste ambiente)

```yaml
services:
  db:
    image: postgres:16
    environment: {POSTGRES_PASSWORD: "${PG_SUPERUSER_PASSWORD}"}
    volumes: [pgdata:/var/lib/postgresql/data]
  api:
    build: ./backend
    env_file: ./backend/.env
    command: uvicorn app.main:app --host 0.0.0.0 --port 8000 --workers 2 --proxy-headers
    volumes: [media:/app/var/storage]
    depends_on: [db]
  proxy:
    image: caddy:2
    ports: ["80:80", "443:443"]
    volumes: [./Caddyfile:/etc/caddy/Caddyfile]
volumes: {pgdata: {}, media: {}}
```

Um `Dockerfile` para o backend ainda não foi escrito (Docker indisponível aqui para validá-lo).

## Tarefas agendadas

```bash
cd backend && python -m scripts.cleanup_expired
```

A cada hora (cron/systemd timer): remove uploads temporários expirados.

## App

- Web: `flutter build web --dart-define=API_BASE_URL=https://api.seu-dominio` e servir `app/build/web` por HTTPS.
- Android: `flutter build appbundle --dart-define=…` (assinatura e conta Play Console pendentes).
- iOS: requer macOS/Xcode e conta Apple Developer.

## Antes de produção (checklist)

- [ ] Endpoint e capacidade da VPS do Qwen validados com `scripts/probe_llm.py`
- [ ] `api.met.no` acessível a partir do servidor; atribuição visível (já implementada)
- [ ] Armazenamento de objetos com criptografia em repouso (trocar `LocalStorage`)
- [ ] Rate limit e cache em Redis se houver mais de uma instância
- [ ] Revisão jurídica: termos, política de privacidade, encarregado (DPO), canal do titular
- [ ] Recuperação de senha e verificação de e-mail
- [ ] Monitoramento (erros, latência do LLM) sem dados pessoais nos logs
- [ ] Tabelas de tamanho reais com permissão de uso
