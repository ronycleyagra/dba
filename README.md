# DBA | Administração de bancos de dados

Aqui reúno scripts, guias e ferramentas que uso no dia a dia como DBA, com foco em **Microsoft SQL Server**. A ideia é facilitar a consulta durante incidentes, registrar soluções que funcionaram e automatizar tarefas recorrentes.

## Onde procurar

O repositório está em construção. Esta é a estrutura prevista para os materiais.

| Preciso de ajuda para… | Pasta | Exemplos |
| --- | --- | --- |
| Investigar lentidão | `scripts/desempenho/` | Planos de execução, Query Store e consultas com alto consumo de CPU |
| Acompanhar a instância | `scripts/monitoramento/` | Sessões ativas, bloqueios, memória e latência de disco |
| Entender o crescimento da tempdb | `scripts/tempdb/` | Espaço por sessão, objetos internos e armazenamento de versões |
| Revisar acessos | `scripts/seguranca/` | Logins, usuários órfãos, funções e permissões |
| Verificar backups e restaurações | `scripts/backup-restore/` | Histórico de backups e testes de restauração |
| Preparar uma migração | `scripts/migracao/` | Inventário de bancos, logins, servidores vinculados e jobs |
| Automatizar rotinas | `ferramentas/` | Utilitários, alertas e tarefas do SQL Server Agent |
| Consultar um procedimento | `docs/` | Guias, listas de verificação e análises de incidentes |

## Antes de executar um script

1. Confira a versão do SQL Server, as permissões necessárias e os parâmetros do script.
2. Confirme a instância e o banco de destino na mesma conexão em que pretende executar o comando.

```sql
SELECT
    SERVERPROPERTY('ServerName')     AS instancia,
    SERVERPROPERTY('ProductVersion') AS versao,
    DB_NAME()                        AS banco_atual,
    ORIGINAL_LOGIN()                 AS login_original;
```

3. Revise o código e teste em homologação. Mesmo consultas de leitura podem consumir CPU, memória e espaço na `tempdb`.
4. Se o script alterar dados ou configurações, defina como validar o resultado e reverter a mudança antes de executá-lo em produção.

## Como documentar um script

Um cabeçalho curto ajuda quem vai executar o script a entender o que ele faz e como interpretar o resultado. Exemplo para uma consulta de diagnóstico da `tempdb` no SQL Server 2019.

```sql
/*
Objetivo       : Identificar as sessões que mais ocupam espaço na tempdb.
Compatibilidade: SQL Server 2019.
Permissão      : VIEW SERVER STATE.
Execução       : Somente leitura, sem parâmetros.
Resultado      : Uma linha por sessão, com o espaço ocupado em MB.
Interpretação  : Compare amostras para identificar sessões em crescimento.
*/
```

## Contribuições

Encontrou um problema ou tem uma sugestão? Abra uma *issue* com a versão do SQL Server, o comportamento observado e o resultado esperado. Para enviar uma melhoria, inclua no *pull request* os passos usados para testá-la.

Antes de publicar scripts, logs ou planos de execução, remova credenciais, dados pessoais e identificadores internos do ambiente.
