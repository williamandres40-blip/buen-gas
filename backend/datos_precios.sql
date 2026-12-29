--
-- PostgreSQL database dump
--

\restrict 2U2fuhXoGh7WMqtRI3ffEeZmlgxet4LazHbk5A4AKGJnpt9o0qyIjLkj3Jp1n47

-- Dumped from database version 18.7
-- Dumped by pg_dump version 18.7

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Data for Name: precios_categoria; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.precios_categoria (id, categoria, precio_base, margen_distribuidor_porc, margen_distribuidor_fijo, margen_cliente_porc, margen_cliente_fijo, margen_ruta_porc, margen_ruta_fijo, vigente_desde, vigente_hasta, activo, notas, fecha_creacion) VALUES (4, '40', 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, '2026-12-16', NULL, true, NULL, '2026-12-16 10:16:17.834047') ON CONFLICT DO NOTHING;
INSERT INTO public.precios_categoria (id, categoria, precio_base, margen_distribuidor_porc, margen_distribuidor_fijo, margen_cliente_porc, margen_cliente_fijo, margen_ruta_porc, margen_ruta_fijo, vigente_desde, vigente_hasta, activo, notas, fecha_creacion) VALUES (5, '100', 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, '2026-12-16', NULL, true, NULL, '2026-12-16 10:16:17.834047') ON CONFLICT DO NOTHING;
INSERT INTO public.precios_categoria (id, categoria, precio_base, margen_distribuidor_porc, margen_distribuidor_fijo, margen_cliente_porc, margen_cliente_fijo, margen_ruta_porc, margen_ruta_fijo, vigente_desde, vigente_hasta, activo, notas, fecha_creacion) VALUES (6, 'OTRAS', 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, '2026-12-16', NULL, true, NULL, '2026-12-16 10:16:17.834047') ON CONFLICT DO NOTHING;
INSERT INTO public.precios_categoria (id, categoria, precio_base, margen_distribuidor_porc, margen_distribuidor_fijo, margen_cliente_porc, margen_cliente_fijo, margen_ruta_porc, margen_ruta_fijo, vigente_desde, vigente_hasta, activo, notas, fecha_creacion) VALUES (1, '10', 52000.00, 10.00, 1.00, 10.00, 1.00, 10.00, 1.00, '2026-12-16', NULL, true, '', '2026-12-16 10:16:17.834047') ON CONFLICT DO NOTHING;
INSERT INTO public.precios_categoria (id, categoria, precio_base, margen_distribuidor_porc, margen_distribuidor_fijo, margen_cliente_porc, margen_cliente_fijo, margen_ruta_porc, margen_ruta_fijo, vigente_desde, vigente_hasta, activo, notas, fecha_creacion) VALUES (2, '20', 50000.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.00, '2026-12-16', NULL, true, '', '2026-12-16 10:16:17.834047') ON CONFLICT DO NOTHING;
INSERT INTO public.precios_categoria (id, categoria, precio_base, margen_distribuidor_porc, margen_distribuidor_fijo, margen_cliente_porc, margen_cliente_fijo, margen_ruta_porc, margen_ruta_fijo, vigente_desde, vigente_hasta, activo, notas, fecha_creacion) VALUES (3, '33', 75000.00, 10.00, 0.00, 0.00, 0.00, 0.00, 0.00, '2026-12-16', NULL, true, '', '2026-12-16 10:16:17.834047') ON CONFLICT DO NOTHING;


--
-- Data for Name: tipos_pipeta; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (1, 'R10', 'Roscogas 10lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (2, 'R20', 'Roscogas 20lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (3, 'R40', 'Roscogas 40lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (4, 'G10', 'Gases Antioquia 10lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (5, 'G40', 'Gases Antioquia 40lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (6, 'C10', 'CIC 10lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (7, 'C100', 'CIC 100lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (8, 'R33', 'Roscogas 33lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (9, 'R100', 'Roscogas 100lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (10, 'G20', 'Gases de Antioquia 20lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (11, 'G33', 'Gases de Antioquia 33lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (12, 'G100', 'Gases de Antioquia 100lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (13, 'F10', 'Fedegas 10lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (14, 'F20', 'Fedegas 20lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (15, 'F33', 'Fedegas 33lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (16, 'F40', 'Fedegas 40lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (17, 'F100', 'Fedegas 100lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (18, 'C20', 'CIC 20lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (19, 'C33', 'CIC 33lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (20, 'C40', 'CIC 40lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (21, 'V10', 'Vidagas 10lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (22, 'V20', 'Vidagas 20lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (23, 'V33', 'Vidagas 33lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (24, 'V40', 'Vidagas 40lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (25, 'V100', 'Vidagas 100lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (26, 'GP10', 'Gas Pais 10lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (27, 'GP20', 'Gas Pais 20lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (28, 'GP33', 'Gas Pais 33lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (29, 'GP40', 'Gas Pais 40lb') ON CONFLICT DO NOTHING;
INSERT INTO public.tipos_pipeta (id, codigo, nombre) VALUES (30, 'GP100', 'Gas Pais 100lb') ON CONFLICT DO NOTHING;


--
-- Data for Name: precios_pipeta; Type: TABLE DATA; Schema: public; Owner: postgres
--



--
-- Name: precios_categoria_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.precios_categoria_id_seq', 7, true);


--
-- Name: precios_pipeta_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.precios_pipeta_id_seq', 1, false);


--
-- Name: tipos_pipeta_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.tipos_pipeta_id_seq', 30, true);


--
-- PostgreSQL database dump complete
--

\unrestrict 2U2fuhXoGh7WMqtRI3ffEeZmlgxet4LazHbk5A4AKGJnpt9o0qyIjLkj3Jp1n47

