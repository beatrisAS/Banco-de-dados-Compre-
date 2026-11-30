<div align="center">

# 🛒 Compre+ · Base de Dados de Vendas

### Um Star Schema completo em MySQL para praticar SQL e Análise de Dados

<br />

![MySQL](https://img.shields.io/badge/MySQL-8.x-4479A1?style=for-the-badge&logo=mysql&logoColor=white)
![Modelo](https://img.shields.io/badge/Modelo-Star_Schema-F59E0B?style=for-the-badge)
![Registros](https://img.shields.io/badge/Registros-12.126-10B981?style=for-the-badge)
![Engine](https://img.shields.io/badge/Engine-InnoDB-6366F1?style=for-the-badge)
![Charset](https://img.shields.io/badge/Charset-utf8mb4-EC4899?style=for-the-badge)

<br />

[**Sobre**](#-sobre-o-projeto) ·
[**Modelo**](#-modelo-de-dados) ·
[**Começando**](#-começando) ·
[**Dados "sujos"**](#-dados-sujos-de-propósito) ·
[**Consultas**](#-consultas-de-exemplo) ·
[**Estrutura**](#-estrutura-do-repositório)

</div>

<br />

---

## 📖 Sobre o projeto

A **Compre+** é uma rede varejista **fictícia** que vende por **lojas físicas, site e aplicativo**, caracterizando um cenário **omnichannel**. Este repositório entrega uma base de dados pronta para estudo, criada com um único script SQL.

O banco `db_vendas` foi modelado em **Star Schema** (modelo estrela), a estrutura mais usada em projetos de **Business Intelligence**, **Data Warehousing** e **dashboards**.

> 💡 **Para quem é?** Estudantes e profissionais que querem praticar `SELECT`, `JOIN`, agregações e tratamento de dados com um cenário realista, sem precisar montar tudo do zero.

### ✨ Destaques

| | |
|---|---|
| ⚡ **Um comando, base pronta** | Um único arquivo cria o banco, as tabelas e todos os dados |
| 🔁 **Reproduzível** | Os dados são gerados de forma determinística: toda execução produz a mesma base |
| ⭐ **Star Schema de verdade** | 1 tabela fato + 4 dimensões, com chaves e relacionamentos 1:N declarados |
| 🧹 **Base "suja" de propósito** | Nulos, duplicatas e padronizações inconsistentes para treinar limpeza de dados |
| ✅ **Validação embutida** | Consultas de conferência de integridade e volume no próprio script |
| 📊 **Pronta para BI** | Estrutura ideal para Power BI, Tableau e similares |

<br />

---

## 🧩 Cenário de negócio

Cada venda registra: **produto**, **quantidade**, **preço praticado**, **desconto**, **data**, **loja ou canal** e **status do pedido**. Com isso, dá para responder perguntas como:

- 💰 Quanto a Compre+ faturou por mês e por ano?
- 📦 Quais categorias e produtos vendem mais?
- 🏪 Qual canal (loja física, site ou app) tem o melhor desempenho?
- 🗺️ Quais regiões do Brasil apresentam melhores resultados?
- 👥 Quem são os clientes que mais compram?
- ↩️ Qual é o impacto dos pedidos devolvidos no resultado?

<br />

---

## ⭐ Modelo de dados

A tabela **`fato_vendas`** fica no centro e se relaciona diretamente com as quatro dimensões. As dimensões **não** se relacionam entre si.

```mermaid
erDiagram
    dim_calendario ||--o{ fato_vendas : "1:N"
    dim_cliente    ||--o{ fato_vendas : "1:N"
    dim_produto    ||--o{ fato_vendas : "1:N"
    dim_loja       ||--o{ fato_vendas : "1:N"

    fato_vendas {
        int     id_venda PK
        int     id_cliente FK
        int     id_produto FK
        int     id_loja FK
        int     id_data FK
        int     quantidade
        decimal preco_unitario
        decimal desconto
        decimal valor_total
        date    data_venda
        date    data_entrega
        varchar status_pedido
    }

    dim_calendario {
        int     id_data PK
        date    data
        int     ano
        int     trimestre
        int     mes
        varchar nome_mes
        int     dia
        varchar dia_semana
        int     numero_dia_semana
        varchar fim_de_semana
    }

    dim_cliente {
        int     id_cliente PK
        varchar nome
        varchar email
        varchar telefone
        varchar genero
        date    data_nascimento
        varchar cidade
        char    estado
        date    data_cadastro
    }

    dim_produto {
        int     id_produto PK
        varchar nome_produto
        varchar categoria
        varchar subcategoria
        varchar marca
        decimal custo
        decimal preco_lista
    }

    dim_loja {
        int     id_loja PK
        varchar nome_loja
        varchar canal
        varchar cidade
        char    estado
        varchar regiao
    }
```

### 🔬 Granularidade

> **Uma linha de `fato_vendas` representa uma ocorrência de venda de um produto, em uma loja, em uma determinada data.**

### 🧮 Regra de cálculo

```text
valor_total = quantidade × preco_unitario × (1 − desconto)
```

### 📋 Tabelas

| Tipo | Tabela | Registros | Função |
|:---:|---|---:|---|
| 🟡 **Fato** | `fato_vendas` | 10.000 | Registra as vendas e suas medidas |
| 🔵 **Dimensão** | `dim_calendario` | 1.096 | Análises por dia, mês, trimestre e ano |
| 🔵 **Dimensão** | `dim_cliente` | 500 | Análises por cliente, cidade e estado |
| 🔵 **Dimensão** | `dim_produto` | 500 | Análises por produto, categoria e marca |
| 🔵 **Dimensão** | `dim_loja` | 30 | Análises por loja, canal e região |

<details>
<summary><b>🔑 Chaves e relacionamentos</b></summary>

<br />

| Dimensão | Chave primária | Chave estrangeira na fato | Cardinalidade |
|---|---|---|:---:|
| `dim_calendario` | `id_data` (formato `AAAAMMDD`) | `fato_vendas.id_data` | 1:N |
| `dim_cliente` | `id_cliente` | `fato_vendas.id_cliente` | 1:N |
| `dim_produto` | `id_produto` | `fato_vendas.id_produto` | 1:N |
| `dim_loja` | `id_loja` | `fato_vendas.id_loja` | 1:N |

> `id_cliente` aceita `NULL`: existem vendas sem cliente identificado.

</details>

<details>
<summary><b>🏪 Canais de venda e regiões</b></summary>

<br />

A dimensão `dim_loja` possui 30 pontos de venda:

| Canal | Qtd. | Observação |
|---|:---:|---|
| `Física` | 26 | Lojas distribuídas pelas 5 regiões do Brasil |
| `Online` | 2 | Site e Site Outlet |
| `App` | 2 | App iOS e App Android |

Regiões presentes: **Sudeste**, **Sul**, **Nordeste**, **Centro-Oeste** e **Norte**.

</details>

<br />

---

## 🚀 Começando

### Pré-requisitos

| Ferramenta | Para que serve |
|---|---|
| [MySQL Community Server 8.0+](https://dev.mysql.com/downloads/mysql/) | Sistema gerenciador do banco de dados |
| [MySQL Workbench](https://dev.mysql.com/downloads/workbench/) | Interface para executar o script e consultar os dados |

> ⚠️ **Importante:** é necessário **MySQL 8.0 ou superior**. O script usa CTEs recursivas, que não existem em versões anteriores.

### Opção 1 · MySQL Workbench

1. Abra o Workbench e conecte-se ao seu servidor.
2. Vá em **File → Open SQL Script** e selecione `db_vendas.sql`.
3. Clique no ícone do raio ⚡ (**Execute**) para rodar o script inteiro.
4. Atualize o painel **Schemas**: o banco `db_vendas` já estará lá.

### Opção 2 · Linha de comando

```bash
mysql -u root -p < db_vendas.sql
```

### Conferindo se deu certo

```sql
USE db_vendas;

SELECT 'dim_calendario' AS tabela, COUNT(*) AS registros FROM dim_calendario
UNION ALL SELECT 'dim_cliente', COUNT(*) FROM dim_cliente
UNION ALL SELECT 'dim_produto', COUNT(*) FROM dim_produto
UNION ALL SELECT 'dim_loja',    COUNT(*) FROM dim_loja
UNION ALL SELECT 'fato_vendas', COUNT(*) FROM fato_vendas;
```

Resultado esperado:

| tabela | registros |
|---|---:|
| dim_calendario | 1096 |
| dim_cliente | 500 |
| dim_produto | 500 |
| dim_loja | 30 |
| fato_vendas | 10000 |

> 🔄 O script **recria** as tabelas com os mesmos nomes. Se você já tem um `db_vendas`, as tabelas serão substituídas.

<br />

---

## 🧹 Dados "sujos" de propósito

A base foi criada com **inconsistências intencionais**, simulando os problemas que aparecem em dados reais. Elas estão na seção 9 do script e servem para exercícios de exploração, tratamento e preparação de dados.

| Tabela | Inconsistência | Como encontrar |
|---|---|---|
| `fato_vendas` | Vendas sem cliente identificado | `WHERE id_cliente IS NULL` |
| `fato_vendas` | 20 registros duplicados | `GROUP BY ... HAVING COUNT(*) > 1` |
| `fato_vendas` | Data de entrega ausente | `WHERE data_entrega IS NULL` |
| `dim_cliente` | E-mail, telefone, gênero e estado nulos | `IS NULL` em cada coluna |
| `dim_cliente` | Gênero abreviado (`'F'` no lugar de `'Feminino'`) | `GROUP BY genero` |
| `dim_cliente` | Cidades com espaço extra no início | `WHERE cidade <> TRIM(cidade)` |
| `dim_cliente` | Nomes em caixa alta | `WHERE nome = UPPER(nome)` |
| `dim_produto` | Marca ausente | `WHERE marca IS NULL` |

> 🎯 **Desafio:** antes de calcular qualquer indicador, tente identificar e tratar essas inconsistências. Elas afetam diretamente os resultados.

<br />

---

## 🔍 Consultas de exemplo

O script já traz uma seção com consultas analíticas. Veja algumas:

<details>
<summary><b>📈 Faturamento por ano e mês</b></summary>

```sql
SELECT c.ano, c.mes, c.nome_mes,
       COUNT(*)           AS qtd_vendas,
       SUM(f.valor_total) AS faturamento
FROM fato_vendas f
JOIN dim_calendario c ON c.id_data = f.id_data
WHERE f.status_pedido = 'Entregue'
GROUP BY c.ano, c.mes, c.nome_mes
ORDER BY c.ano, c.mes;
```

</details>

<details>
<summary><b>📦 Faturamento por categoria</b></summary>

```sql
SELECT p.categoria,
       SUM(f.quantidade)  AS unidades_vendidas,
       SUM(f.valor_total) AS faturamento
FROM fato_vendas f
JOIN dim_produto p ON p.id_produto = f.id_produto
WHERE f.status_pedido = 'Entregue'
GROUP BY p.categoria
ORDER BY faturamento DESC;
```

</details>

<details>
<summary><b>🏪 Desempenho por canal</b></summary>

```sql
SELECT l.canal,
       COUNT(*)                     AS qtd_vendas,
       SUM(f.valor_total)           AS faturamento,
       ROUND(AVG(f.valor_total), 2) AS ticket_medio
FROM fato_vendas f
JOIN dim_loja l ON l.id_loja = f.id_loja
WHERE f.status_pedido = 'Entregue'
GROUP BY l.canal
ORDER BY faturamento DESC;
```

</details>

<details>
<summary><b>🏆 Top 10 clientes</b></summary>

```sql
SELECT cl.id_cliente, cl.nome,
       COUNT(*)           AS qtd_compras,
       SUM(f.valor_total) AS total_comprado
FROM fato_vendas f
JOIN dim_cliente cl ON cl.id_cliente = f.id_cliente
WHERE f.status_pedido = 'Entregue'
GROUP BY cl.id_cliente, cl.nome
ORDER BY total_comprado DESC
LIMIT 10;
```

</details>

<details>
<summary><b>↩️ Impacto das devoluções por ano</b></summary>

```sql
SELECT c.ano,
       SUM(CASE WHEN f.status_pedido = 'Devolvido' THEN f.valor_total ELSE 0 END) AS valor_devolvido,
       SUM(f.valor_total) AS valor_bruto,
       ROUND(100 * SUM(CASE WHEN f.status_pedido = 'Devolvido' THEN f.valor_total ELSE 0 END)
                 / SUM(f.valor_total), 2) AS pct_devolvido
FROM fato_vendas f
JOIN dim_calendario c ON c.id_data = f.id_data
GROUP BY c.ano
ORDER BY c.ano;
```

</details>

<br />

---

## 🗂️ Estrutura do repositório

```text
compre-mais-db/
│
├── db_vendas.sql     # Script completo: banco, tabelas, dados e consultas
└── README.md         # Este arquivo
```

### 📜 Organização do script

| Seção | Conteúdo |
|:---:|---|
| 1 | Configuração inicial e criação do banco |
| 2 | Recriação das tabelas |
| 3 | Criação das dimensões |
| 4 | Criação da tabela fato |
| 5 | Carga das dimensões |
| 6 | Carga da tabela fato |
| 7 | Reativação das chaves estrangeiras |
| 9 | Inconsistências intencionais |
| 10 | Validação da carga |
| 11 | Consultas analíticas de exemplo |

<br />

---

## 🛠️ Detalhes técnicos

| Característica | Configuração |
|---|---|
| **SGBD** | MySQL 8.x |
| **Mecanismo de armazenamento** | InnoDB, com suporte a transações e chaves estrangeiras |
| **Codificação** | `utf8mb4`, com suporte completo a acentos, símbolos e emojis |
| **Collation** | `utf8mb4_0900_ai_ci` |
| **Geração dos dados** | CTEs recursivas + `CRC32` (determinístico) |
| **Convenção de nomes** | `dim_` para dimensões, `fato_` para a fato, `snake_case`, prefixo `id_` nas chaves |
| **Período das vendas** | 01/01/2023 a 31/12/2025 (entregas podem avançar para 2026) |

> 📝 Todos os dados são **fictícios**, gerados por script. Nomes de clientes, produtos e lojas não representam pessoas ou empresas reais.

<br />

---

## 📚 Para continuar estudando

| Recurso | Link |
|---|---|
| MySQL 8.4 Reference Manual | [dev.mysql.com/doc/refman/8.4](https://dev.mysql.com/doc/refman/8.4/en/) |
| Tutorial de SQL (W3Schools) | [w3schools.com/sql](https://www.w3schools.com/sql/) |

<br />

---

<div align="center">

**Gostou do projeto? Deixe uma ⭐ no repositório!**

Feito com 💙 para quem está aprendendo a transformar dados em informação.

</div>
