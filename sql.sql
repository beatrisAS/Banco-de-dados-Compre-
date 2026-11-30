-- =====================================================================
-- BASE DE DADOS: db_vendas  (Compre+)
-- Modelo dimensional: STAR SCHEMA
-- SGBD: MySQL 8.x  |  Engine: InnoDB  |  Charset: utf8mb4
--
-- Estrutura:
--   1 tabela fato ....... fato_vendas      (10.000 registros)
--   4 dimensoes ......... dim_calendario   (1.096 registros)
--                         dim_cliente      (500 registros)
--                         dim_produto      (500 registros)
--                         dim_loja         (30 registros)
--
-- Periodo das vendas: 01/01/2023 a 31/12/2025
--
-- Observacoes:
--   * Requer MySQL 8.0+ (usa CTEs recursivas para gerar os dados).
--   * Os dados sao gerados de forma DETERMINISTICA (CRC32), ou seja,
--     toda execucao do script produz exatamente a mesma base.
--   * A verificacao de chaves estrangeiras e desativada durante a carga
--     e as tabelas existentes com os mesmos nomes sao recriadas.
--   * A base e "suja": possui inconsistencias intencionais para
--     exercicios de exploracao e tratamento de dados (secao 9).
-- =====================================================================


-- =====================================================================
-- 1. CONFIGURACAO INICIAL E CRIACAO DO BANCO
-- =====================================================================
SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;
SET SESSION cte_max_recursion_depth = 20000;   -- necessario para gerar 10.000 linhas

CREATE DATABASE IF NOT EXISTS db_vendas
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_ai_ci;

USE db_vendas;


-- =====================================================================
-- 2. RECRIACAO DAS TABELAS (primeiro a fato, depois as dimensoes)
-- =====================================================================
DROP TABLE IF EXISTS fato_vendas;
DROP TABLE IF EXISTS dim_calendario;
DROP TABLE IF EXISTS dim_cliente;
DROP TABLE IF EXISTS dim_produto;
DROP TABLE IF EXISTS dim_loja;


-- =====================================================================
-- 3. DIMENSOES
-- =====================================================================

-- 3.1 DIMENSAO CALENDARIO
-- A chave e o proprio valor da data no formato AAAAMMDD (ex.: 20250131)
CREATE TABLE dim_calendario (
    id_data           INT          NOT NULL,
    `data`            DATE         NOT NULL,
    ano               SMALLINT     NOT NULL,
    trimestre         TINYINT      NOT NULL,
    mes               TINYINT      NOT NULL,
    nome_mes          VARCHAR(15)  NOT NULL,
    dia               TINYINT      NOT NULL,
    dia_semana        VARCHAR(15)  NOT NULL,
    numero_dia_semana TINYINT      NOT NULL,   -- 1 = Domingo ... 7 = Sabado
    fim_de_semana     VARCHAR(3)   NOT NULL,   -- 'Sim' ou 'Não'
    PRIMARY KEY (id_data),
    UNIQUE KEY uk_calendario_data (`data`)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci;

-- 3.2 DIMENSAO CLIENTE
CREATE TABLE dim_cliente (
    id_cliente      INT          NOT NULL AUTO_INCREMENT,
    nome            VARCHAR(100) NOT NULL,
    email           VARCHAR(100),
    telefone        VARCHAR(20),
    genero          VARCHAR(20),
    data_nascimento DATE,
    cidade          VARCHAR(60),
    estado          CHAR(2),
    data_cadastro   DATE,
    PRIMARY KEY (id_cliente)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci;

-- 3.3 DIMENSAO PRODUTO
CREATE TABLE dim_produto (
    id_produto   INT           NOT NULL AUTO_INCREMENT,
    nome_produto VARCHAR(100)  NOT NULL,
    categoria    VARCHAR(50),
    subcategoria VARCHAR(50),
    marca        VARCHAR(50),
    custo        DECIMAL(10,2),
    preco_lista  DECIMAL(10,2),
    PRIMARY KEY (id_produto)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci;

-- 3.4 DIMENSAO LOJA (lojas fisicas, site e aplicativo)
CREATE TABLE dim_loja (
    id_loja   INT          NOT NULL AUTO_INCREMENT,
    nome_loja VARCHAR(100) NOT NULL,
    canal     VARCHAR(10)  NOT NULL,   -- 'Online', 'App' ou 'Física'
    cidade    VARCHAR(60),
    estado    CHAR(2),
    regiao    VARCHAR(20),
    PRIMARY KEY (id_loja)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci;


-- =====================================================================
-- 4. TABELA FATO
-- Granularidade: uma linha representa uma ocorrencia de venda de um
-- produto, em uma loja, para uma determinada data.
-- valor_total = quantidade * preco_unitario * (1 - desconto)
-- =====================================================================
CREATE TABLE fato_vendas (
    id_venda       INT            NOT NULL AUTO_INCREMENT,
    id_cliente     INT            NULL,                 -- NULL = venda sem cliente identificado
    id_produto     INT            NOT NULL,
    id_loja        INT            NOT NULL,
    id_data        INT            NOT NULL,
    quantidade     INT            NOT NULL,
    preco_unitario DECIMAL(10,2)  NOT NULL,
    desconto       DECIMAL(4,2)   NOT NULL DEFAULT 0.00, -- percentual em decimal (0.10 = 10%)
    valor_total    DECIMAL(12,2)  NOT NULL,
    data_venda     DATE           NOT NULL,
    data_entrega   DATE,
    status_pedido  VARCHAR(20)    NOT NULL,             -- 'Entregue' ou 'Devolvido'
    PRIMARY KEY (id_venda),
    CONSTRAINT fk_vendas_cliente  FOREIGN KEY (id_cliente) REFERENCES dim_cliente    (id_cliente),
    CONSTRAINT fk_vendas_produto  FOREIGN KEY (id_produto) REFERENCES dim_produto    (id_produto),
    CONSTRAINT fk_vendas_loja     FOREIGN KEY (id_loja)    REFERENCES dim_loja       (id_loja),
    CONSTRAINT fk_vendas_data     FOREIGN KEY (id_data)    REFERENCES dim_calendario (id_data)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4
  COLLATE = utf8mb4_0900_ai_ci;

SHOW TABLES;


-- =====================================================================
-- 5. CARGA DAS DIMENSOES
-- =====================================================================

-- 5.1 dim_calendario: 1.096 dias (2023, 2024 [bissexto] e 2025)
INSERT INTO dim_calendario
    (id_data, `data`, ano, trimestre, mes, nome_mes, dia, dia_semana, numero_dia_semana, fim_de_semana)
WITH RECURSIVE datas (d) AS (
    SELECT DATE('2023-01-01')
    UNION ALL
    SELECT DATE_ADD(d, INTERVAL 1 DAY) FROM datas WHERE d < DATE('2025-12-31')
)
SELECT
    CAST(DATE_FORMAT(d, '%Y%m%d') AS UNSIGNED),
    d,
    YEAR(d),
    QUARTER(d),
    MONTH(d),
    ELT(MONTH(d), 'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho',
                  'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro'),
    DAY(d),
    ELT(DAYOFWEEK(d), 'Domingo', 'Segunda-feira', 'Terça-feira', 'Quarta-feira',
                      'Quinta-feira', 'Sexta-feira', 'Sábado'),
    DAYOFWEEK(d),
    IF(DAYOFWEEK(d) IN (1, 7), 'Sim', 'Não')
FROM datas
ORDER BY d;


-- 5.2 dim_cliente: 500 clientes (20 nomes x 25 sobrenomes = combinacoes unicas)
INSERT INTO dim_cliente
    (nome, email, telefone, genero, data_nascimento, cidade, estado, data_cadastro)
WITH RECURSIVE seq (n) AS (
    SELECT 1
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 500
),
base AS (
    SELECT
        n,
        1 + MOD(n - 1, 20)                         AS i_nome,
        1 + MOD(FLOOR((n - 1) / 20), 25)           AS i_sobrenome,
        1 + MOD(CRC32(CONCAT('cidade', n)), 12)    AS i_cidade
    FROM seq
),
pessoa AS (
    SELECT
        n,
        i_cidade,
        ELT(i_nome, 'Ana', 'Bruno', 'Carla', 'Diego', 'Elisa', 'Felipe', 'Gabriela',
                    'Henrique', 'Isabela', 'Lucas', 'Mariana', 'Nicolas', 'Olivia',
                    'Pedro', 'Rafaela', 'Rodrigo', 'Sandra', 'Thiago', 'Vanessa', 'Vitor')
                                                   AS primeiro,
        ELT(i_sobrenome, 'Souza', 'Lima', 'Mendes', 'Alves', 'Rocha', 'Silva', 'Santos',
                         'Oliveira', 'Pereira', 'Costa', 'Ribeiro', 'Martins', 'Carvalho',
                         'Gomes', 'Barbosa', 'Ferreira', 'Cardoso', 'Teixeira', 'Moreira',
                         'Nunes', 'Freitas', 'Pinto', 'Correia', 'Dias', 'Machado')
                                                   AS sobrenome,
        IF(MOD(i_nome, 2) = 1, 'Feminino', 'Masculino') AS genero
    FROM base
)
SELECT
    CONCAT(primeiro, ' ', sobrenome),
    LOWER(CONCAT(primeiro, '.', sobrenome, n, '@email.com')),
    CONCAT('(',
           ELT(i_cidade, '11', '21', '31', '41', '71', '51', '81', '85', '61', '92', '19', '62'),
           ') 9', LPAD(MOD(CRC32(CONCAT('tel', n)), 100000000), 8, '0')),
    genero,
    DATE_ADD('1960-01-01', INTERVAL MOD(CRC32(CONCAT('nasc', n)), 14600) DAY),
    ELT(i_cidade, 'São Paulo', 'Rio de Janeiro', 'Belo Horizonte', 'Curitiba', 'Salvador',
                  'Porto Alegre', 'Recife', 'Fortaleza', 'Brasília', 'Manaus',
                  'Campinas', 'Goiânia'),
    ELT(i_cidade, 'SP', 'RJ', 'MG', 'PR', 'BA', 'RS', 'PE', 'CE', 'DF', 'AM', 'SP', 'GO'),
    DATE_ADD('2022-01-01', INTERVAL MOD(CRC32(CONCAT('cad', n)), 730) DAY)
FROM pessoa
ORDER BY n;


-- 5.3 dim_produto: 500 produtos (25 itens-base x 20 marcas)
INSERT INTO dim_produto
    (nome_produto, categoria, subcategoria, marca, custo, preco_lista)
WITH RECURSIVE seq (n) AS (
    SELECT 1
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 500
),
catalogo (i, nome, categoria, subcategoria, custo_base) AS (
    SELECT  1, 'Smartphone',           'Eletrônicos',      'Celulares',     1200 UNION ALL
    SELECT  2, 'Notebook',             'Eletrônicos',      'Computadores',  3000 UNION ALL
    SELECT  3, 'Tablet',               'Eletrônicos',      'Computadores',  1100 UNION ALL
    SELECT  4, 'Fone Bluetooth',       'Eletrônicos',      'Áudio',          150 UNION ALL
    SELECT  5, 'Smart TV 50 Polegadas','Eletrônicos',      'TV e Vídeo',    1800 UNION ALL
    SELECT  6, 'Air Fryer 4L',         'Eletrodomésticos', 'Cozinha',        250 UNION ALL
    SELECT  7, 'Liquidificador',       'Eletrodomésticos', 'Cozinha',         90 UNION ALL
    SELECT  8, 'Cafeteira Elétrica',   'Eletrodomésticos', 'Cozinha',        120 UNION ALL
    SELECT  9, 'Aspirador de Pó',      'Eletrodomésticos', 'Limpeza',        200 UNION ALL
    SELECT 10, 'Ventilador',           'Eletrodomésticos', 'Climatização',   130 UNION ALL
    SELECT 11, 'Cadeira de Escritório','Móveis',           'Escritório',     450 UNION ALL
    SELECT 12, 'Mesa de Escritório',   'Móveis',           'Escritório',     380 UNION ALL
    SELECT 13, 'Estante',              'Móveis',           'Sala',           260 UNION ALL
    SELECT 14, 'Sofá 3 Lugares',       'Móveis',           'Sala',          1100 UNION ALL
    SELECT 15, 'Guarda-Roupa',         'Móveis',           'Quarto',         900 UNION ALL
    SELECT 16, 'Tênis de Corrida',     'Esportes',         'Calçados',       200 UNION ALL
    SELECT 17, 'Bicicleta Aro 29',     'Esportes',         'Ciclismo',       900 UNION ALL
    SELECT 18, 'Halteres 10kg',        'Esportes',         'Musculação',     110 UNION ALL
    SELECT 19, 'Bola de Futebol',      'Esportes',         'Futebol',         60 UNION ALL
    SELECT 20, 'Barraca de Camping',   'Esportes',         'Camping',        220 UNION ALL
    SELECT 21, 'Camiseta Básica',      'Moda',             'Roupas',          25 UNION ALL
    SELECT 22, 'Calça Jeans',          'Moda',             'Roupas',          70 UNION ALL
    SELECT 23, 'Jaqueta',              'Moda',             'Roupas',         130 UNION ALL
    SELECT 24, 'Mochila',              'Moda',             'Acessórios',      60 UNION ALL
    SELECT 25, 'Relógio Casual',       'Moda',             'Acessórios',      90
),
base AS (
    SELECT
        n,
        1 + MOD(n - 1, 25)          AS i_item,
        1 + FLOOR((n - 1) / 25)     AS i_marca
    FROM seq
),
produto AS (
    SELECT
        b.n,
        c.nome,
        c.categoria,
        c.subcategoria,
        ELT(b.i_marca, 'Alfa', 'Beta', 'Gama', 'Delta', 'Orion', 'Vega', 'Nova', 'Titan',
                       'Atlas', 'Zenith', 'Lume', 'Apex', 'Pulse', 'Aero', 'Boreal',
                       'Cosmo', 'Duna', 'Eco', 'Fenix', 'Solaris')               AS marca,
        ROUND(c.custo_base * (0.80 + MOD(CRC32(CONCAT('custo', b.n)), 50) / 100), 2) AS custo
    FROM base b
    JOIN catalogo c ON c.i = b.i_item
)
SELECT
    CONCAT(nome, ' ', marca),
    categoria,
    subcategoria,
    marca,
    custo,
    ROUND(custo * (1.25 + MOD(CRC32(CONCAT('markup', n)), 40) / 100), 2)
FROM produto
ORDER BY n;


-- 5.4 dim_loja: 30 lojas/canais (26 fisicas + 2 site + 2 app)
INSERT INTO dim_loja (nome_loja, canal, cidade, estado, regiao) VALUES
-- Sudeste
('Compre+ Paulista',             'Física', 'São Paulo',      'SP', 'Sudeste'),
('Compre+ Ibirapuera',           'Física', 'São Paulo',      'SP', 'Sudeste'),
('Compre+ Tatuapé',              'Física', 'São Paulo',      'SP', 'Sudeste'),
('Compre+ Campinas Centro',      'Física', 'Campinas',       'SP', 'Sudeste'),
('Compre+ Copacabana',           'Física', 'Rio de Janeiro', 'RJ', 'Sudeste'),
('Compre+ Barra da Tijuca',      'Física', 'Rio de Janeiro', 'RJ', 'Sudeste'),
('Compre+ Savassi',              'Física', 'Belo Horizonte', 'MG', 'Sudeste'),
('Compre+ Pampulha',             'Física', 'Belo Horizonte', 'MG', 'Sudeste'),
('Compre+ Uberlândia Centro',    'Física', 'Uberlândia',     'MG', 'Sudeste'),
('Compre+ Praia do Canto',       'Física', 'Vitória',        'ES', 'Sudeste'),
-- Sul
('Compre+ Batel',                'Física', 'Curitiba',       'PR', 'Sul'),
('Compre+ Água Verde',           'Física', 'Curitiba',       'PR', 'Sul'),
('Compre+ Moinhos de Vento',     'Física', 'Porto Alegre',   'RS', 'Sul'),
('Compre+ Centro Histórico',     'Física', 'Porto Alegre',   'RS', 'Sul'),
('Compre+ Florianópolis Centro', 'Física', 'Florianópolis',  'SC', 'Sul'),
-- Nordeste
('Compre+ Pituba',               'Física', 'Salvador',       'BA', 'Nordeste'),
('Compre+ Salvador Barra',       'Física', 'Salvador',       'BA', 'Nordeste'),
('Compre+ Boa Viagem',           'Física', 'Recife',         'PE', 'Nordeste'),
('Compre+ Aldeota',              'Física', 'Fortaleza',      'CE', 'Nordeste'),
('Compre+ Ponta Negra',          'Física', 'Natal',          'RN', 'Nordeste'),
-- Centro-Oeste
('Compre+ Asa Sul',              'Física', 'Brasília',       'DF', 'Centro-Oeste'),
('Compre+ Taguatinga',           'Física', 'Brasília',       'DF', 'Centro-Oeste'),
('Compre+ Setor Bueno',          'Física', 'Goiânia',        'GO', 'Centro-Oeste'),
('Compre+ Campo Grande Centro',  'Física', 'Campo Grande',   'MS', 'Centro-Oeste'),
-- Norte
('Compre+ Manaus Centro',        'Física', 'Manaus',         'AM', 'Norte'),
('Compre+ Nazaré',               'Física', 'Belém',          'PA', 'Norte'),
-- Canais digitais (operacao centralizada em Sao Paulo)
('Compre+ Site',                 'Online', 'São Paulo',      'SP', 'Sudeste'),
('Compre+ Site Outlet',          'Online', 'São Paulo',      'SP', 'Sudeste'),
('Compre+ App iOS',              'App',    'São Paulo',      'SP', 'Sudeste'),
('Compre+ App Android',          'App',    'São Paulo',      'SP', 'Sudeste');


-- =====================================================================
-- 6. CARGA DA TABELA FATO
-- 9.980 vendas geradas + 20 duplicatas intencionais (secao 9) = 10.000
-- =====================================================================
INSERT INTO fato_vendas
    (id_cliente, id_produto, id_loja, id_data, quantidade, preco_unitario,
     desconto, valor_total, data_venda, data_entrega, status_pedido)
WITH RECURSIVE seq (n) AS (
    SELECT 1
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 9980
),
sorteio AS (
    SELECT
        n,
        -- ~3% das vendas ficam sem cliente identificado (NULL)
        IF(MOD(CRC32(CONCAT('nulo', n)), 100) < 3,
           NULL,
           1 + MOD(CRC32(CONCAT('cli', n)), 500))                       AS id_cliente,
        1 + MOD(CRC32(CONCAT('prod', n)), 500)                          AS id_produto,
        1 + MOD(CRC32(CONCAT('loja', n)), 30)                           AS id_loja,
        DATE_ADD('2023-01-01', INTERVAL MOD(CRC32(CONCAT('data', n)), 1096) DAY) AS data_venda,
        1 + MOD(CRC32(CONCAT('qtd', n)), 5)                             AS quantidade,
        CAST(ELT(1 + MOD(CRC32(CONCAT('desc', n)), 8),
                 '0.00', '0.00', '0.00', '0.05', '0.05', '0.10', '0.15', '0.20')
             AS DECIMAL(4,2))                                           AS desconto,
        MOD(CRC32(CONCAT('sts', n)), 100)                               AS r_status,
        MOD(CRC32(CONCAT('ent', n)), 9)                                 AS r_entrega
    FROM seq
),
vendas AS (
    SELECT
        s.*,
        p.preco_lista AS preco_unitario,
        l.canal
    FROM sorteio s
    JOIN dim_produto p ON p.id_produto = s.id_produto
    JOIN dim_loja    l ON l.id_loja    = s.id_loja
)
SELECT
    v.id_cliente,
    v.id_produto,
    v.id_loja,
    CAST(DATE_FORMAT(v.data_venda, '%Y%m%d') AS UNSIGNED),
    v.quantidade,
    v.preco_unitario,
    v.desconto,
    ROUND(v.quantidade * v.preco_unitario * (1 - v.desconto), 2),
    v.data_venda,
    -- loja fisica: entrega no mesmo dia | App/Online: 2 a 10 dias depois
    IF(v.canal = 'Física', v.data_venda, DATE_ADD(v.data_venda, INTERVAL 2 + v.r_entrega DAY)),
    -- ~8% dos pedidos sao devolvidos
    IF(v.r_status < 92, 'Entregue', 'Devolvido')
FROM vendas v
ORDER BY v.n;


-- =====================================================================
-- 7. REATIVACAO DAS CHAVES ESTRANGEIRAS
-- =====================================================================
SET FOREIGN_KEY_CHECKS = 1;


-- =====================================================================
-- 8. (reservado) - ver secao 9 para a "sujeira" intencional
-- =====================================================================


-- =====================================================================
-- 9. INCONSISTENCIAS INTENCIONAIS (BASE "SUJA")
-- Servem para exercicios de exploracao, tratamento e preparacao de dados
-- =====================================================================
SET SQL_SAFE_UPDATES = 0;   -- o Workbench bloqueia UPDATE sem chave simples no WHERE

-- 9.1 dim_cliente: valores ausentes (NULL)
UPDATE dim_cliente SET email    = NULL WHERE MOD(id_cliente, 37) = 0;
UPDATE dim_cliente SET telefone = NULL WHERE MOD(id_cliente, 13) = 0;
UPDATE dim_cliente SET genero   = NULL WHERE MOD(id_cliente, 29) = 0;
UPDATE dim_cliente SET estado   = NULL WHERE MOD(id_cliente, 53) = 0;

-- 9.2 dim_cliente: padronizacao inconsistente
UPDATE dim_cliente SET genero = 'F'                  WHERE genero = 'Feminino' AND MOD(id_cliente, 17) = 0;  -- abreviado
UPDATE dim_cliente SET cidade = CONCAT(' ', cidade)  WHERE MOD(id_cliente, 31) = 0;                          -- espaco extra
UPDATE dim_cliente SET nome   = UPPER(nome)          WHERE MOD(id_cliente, 19) = 0;                          -- caixa alta

-- 9.3 dim_produto: marca ausente
UPDATE dim_produto SET marca = NULL WHERE MOD(id_produto, 47) = 0;

-- 9.4 fato_vendas: data de entrega ausente
UPDATE fato_vendas SET data_entrega = NULL WHERE MOD(id_venda, 97) = 0;

-- 9.5 fato_vendas: 20 registros duplicados (copias exatas, exceto id_venda)
INSERT INTO fato_vendas
    (id_cliente, id_produto, id_loja, id_data, quantidade, preco_unitario,
     desconto, valor_total, data_venda, data_entrega, status_pedido)
SELECT
    id_cliente, id_produto, id_loja, id_data, quantidade, preco_unitario,
    desconto, valor_total, data_venda, data_entrega, status_pedido
FROM fato_vendas
WHERE MOD(id_venda, 499) = 0;

-- 9.6 Vendas sem cliente identificado: ja geradas na carga (id_cliente IS NULL)

SET SQL_SAFE_UPDATES = 1;


-- =====================================================================
-- 10. VALIDACAO DA CARGA
-- =====================================================================

-- 10.1 Quantidade de registros por tabela (esperado: 1096, 500, 500, 30, 10000)
SELECT 'dim_calendario' AS tabela, COUNT(*) AS registros FROM dim_calendario
UNION ALL SELECT 'dim_cliente',  COUNT(*) FROM dim_cliente
UNION ALL SELECT 'dim_produto',  COUNT(*) FROM dim_produto
UNION ALL SELECT 'dim_loja',     COUNT(*) FROM dim_loja
UNION ALL SELECT 'fato_vendas',  COUNT(*) FROM fato_vendas;

-- 10.2 Periodo das vendas e das entregas
SELECT MIN(data_venda)   AS primeira_venda,
       MAX(data_venda)   AS ultima_venda,
       MAX(data_entrega) AS ultima_entrega      -- pode avancar para 2026
FROM fato_vendas;

-- 10.3 Integridade: vendas sem correspondencia nas dimensoes (esperado: 0 em todas)
SELECT
    SUM(p.id_produto IS NULL) AS sem_produto,
    SUM(l.id_loja    IS NULL) AS sem_loja,
    SUM(d.id_data    IS NULL) AS sem_data
FROM fato_vendas f
LEFT JOIN dim_produto    p ON p.id_produto = f.id_produto
LEFT JOIN dim_loja       l ON l.id_loja    = f.id_loja
LEFT JOIN dim_calendario d ON d.id_data    = f.id_data;

-- 10.4 Conferencia da formula do valor_total (esperado: 0 divergencias)
SELECT COUNT(*) AS divergencias
FROM fato_vendas
WHERE valor_total <> ROUND(quantidade * preco_unitario * (1 - desconto), 2);

-- 10.5 Vendas sem cliente identificado
SELECT COUNT(*) AS vendas_sem_cliente FROM fato_vendas WHERE id_cliente IS NULL;

-- 10.6 Duplicatas na tabela fato (esperado: 20 grupos duplicados)
SELECT id_cliente, id_produto, id_loja, id_data, quantidade, valor_total, COUNT(*) AS ocorrencias
FROM fato_vendas
GROUP BY id_cliente, id_produto, id_loja, id_data, quantidade, valor_total
HAVING COUNT(*) > 1;

-- 10.7 Inconsistencias nas dimensoes
SELECT genero, COUNT(*) AS qtd FROM dim_cliente GROUP BY genero;              -- 'Feminino', 'F', NULL...
SELECT cidade, COUNT(*) AS qtd FROM dim_cliente GROUP BY cidade ORDER BY cidade; -- cidades com espaco extra


-- =====================================================================
-- 11. EXEMPLOS DE CONSULTAS ANALITICAS (Star Schema: fato + dimensoes)
-- =====================================================================

-- 11.1 Faturamento por ano e mes (somente pedidos entregues)
SELECT c.ano, c.mes, c.nome_mes,
       COUNT(*)                AS qtd_vendas,
       SUM(f.valor_total)      AS faturamento
FROM fato_vendas f
JOIN dim_calendario c ON c.id_data = f.id_data
WHERE f.status_pedido = 'Entregue'
GROUP BY c.ano, c.mes, c.nome_mes
ORDER BY c.ano, c.mes;

-- 11.2 Faturamento por categoria de produto
SELECT p.categoria,
       SUM(f.quantidade)  AS unidades_vendidas,
       SUM(f.valor_total) AS faturamento
FROM fato_vendas f
JOIN dim_produto p ON p.id_produto = f.id_produto
WHERE f.status_pedido = 'Entregue'
GROUP BY p.categoria
ORDER BY faturamento DESC;

-- 11.3 Faturamento por canal de venda
SELECT l.canal,
       COUNT(*)           AS qtd_vendas,
       SUM(f.valor_total) AS faturamento,
       ROUND(AVG(f.valor_total), 2) AS ticket_medio
FROM fato_vendas f
JOIN dim_loja l ON l.id_loja = f.id_loja
WHERE f.status_pedido = 'Entregue'
GROUP BY l.canal
ORDER BY faturamento DESC;

-- 11.4 Desempenho por regiao
SELECT l.regiao,
       SUM(f.valor_total) AS faturamento
FROM fato_vendas f
JOIN dim_loja l ON l.id_loja = f.id_loja
WHERE f.status_pedido = 'Entregue'
GROUP BY l.regiao
ORDER BY faturamento DESC;

-- 11.5 Top 10 clientes por valor comprado (ignora vendas sem cliente)
SELECT cl.id_cliente, cl.nome,
       COUNT(*)           AS qtd_compras,
       SUM(f.valor_total) AS total_comprado
FROM fato_vendas f
JOIN dim_cliente cl ON cl.id_cliente = f.id_cliente
WHERE f.status_pedido = 'Entregue'
GROUP BY cl.id_cliente, cl.nome
ORDER BY total_comprado DESC
LIMIT 10;

-- 11.6 Impacto das devolucoes por ano
SELECT c.ano,
       SUM(CASE WHEN f.status_pedido = 'Devolvido' THEN f.valor_total ELSE 0 END) AS valor_devolvido,
       SUM(f.valor_total)                                                         AS valor_bruto,
       ROUND(100 * SUM(CASE WHEN f.status_pedido = 'Devolvido' THEN f.valor_total ELSE 0 END)
                 / SUM(f.valor_total), 2)                                         AS pct_devolvido
FROM fato_vendas f
JOIN dim_calendario c ON c.id_data = f.id_data
GROUP BY c.ano
ORDER BY c.ano;

-- 11.7 Vendas por dia da semana: fim de semana x dias uteis
SELECT c.fim_de_semana,
       COUNT(*)           AS qtd_vendas,
       SUM(f.valor_total) AS faturamento
FROM fato_vendas f
JOIN dim_calendario c ON c.id_data = f.id_data
GROUP BY c.fim_de_semana;
