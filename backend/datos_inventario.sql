--
-- PostgreSQL database dump
--

\restrict jyQWZrlqnNtBVY5sZ96NK9awAnQx4Wgn5CGOTHt1cSgOuW4MpKrHC65i6ULFN3L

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
-- Data for Name: ubicaciones; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.ubicaciones (id, codigo, nombre, tipo, responsable) VALUES (1, 'BOD-01', 'Bodega Principal', 'BODEGA', 'Admin') ON CONFLICT DO NOTHING;
INSERT INTO public.ubicaciones (id, codigo, nombre, tipo, responsable) VALUES (2, 'BOD-02', 'Bodega Auxiliar', 'BODEGA', 'Admin') ON CONFLICT DO NOTHING;
INSERT INTO public.ubicaciones (id, codigo, nombre, tipo, responsable) VALUES (3, 'MOD-01', 'Módulo Calatrava', 'MODULO', 'Humberto') ON CONFLICT DO NOTHING;
INSERT INTO public.ubicaciones (id, codigo, nombre, tipo, responsable) VALUES (4, 'MOD-02', 'Módulo Centro', 'MODULO', 'Pendiente') ON CONFLICT DO NOTHING;
INSERT INTO public.ubicaciones (id, codigo, nombre, tipo, responsable) VALUES (5, 'MOD-03', 'Módulo Norte', 'MODULO', 'Juan Perez') ON CONFLICT DO NOTHING;
INSERT INTO public.ubicaciones (id, codigo, nombre, tipo, responsable) VALUES (6, 'C1', 'carro', 'CARRO', '') ON CONFLICT DO NOTHING;


--
-- Data for Name: inventario; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.inventario (id, ubicacion_id, tipo_pipeta_id, cantidad_llenos, cantidad_vacios) VALUES (3, 1, 10, 50, 1) ON CONFLICT DO NOTHING;
INSERT INTO public.inventario (id, ubicacion_id, tipo_pipeta_id, cantidad_llenos, cantidad_vacios) VALUES (5, 1, 26, 50, 1) ON CONFLICT DO NOTHING;
INSERT INTO public.inventario (id, ubicacion_id, tipo_pipeta_id, cantidad_llenos, cantidad_vacios) VALUES (6, 1, 24, 50, 70) ON CONFLICT DO NOTHING;
INSERT INTO public.inventario (id, ubicacion_id, tipo_pipeta_id, cantidad_llenos, cantidad_vacios) VALUES (7, 1, 28, 50, 1) ON CONFLICT DO NOTHING;
INSERT INTO public.inventario (id, ubicacion_id, tipo_pipeta_id, cantidad_llenos, cantidad_vacios) VALUES (8, 2, 1, 0, 0) ON CONFLICT DO NOTHING;
INSERT INTO public.inventario (id, ubicacion_id, tipo_pipeta_id, cantidad_llenos, cantidad_vacios) VALUES (1, 1, 3, 35, 5) ON CONFLICT DO NOTHING;
INSERT INTO public.inventario (id, ubicacion_id, tipo_pipeta_id, cantidad_llenos, cantidad_vacios) VALUES (12, 6, 2, 0, 1) ON CONFLICT DO NOTHING;
INSERT INTO public.inventario (id, ubicacion_id, tipo_pipeta_id, cantidad_llenos, cantidad_vacios) VALUES (13, 6, 6, 0, 55) ON CONFLICT DO NOTHING;
INSERT INTO public.inventario (id, ubicacion_id, tipo_pipeta_id, cantidad_llenos, cantidad_vacios) VALUES (2, 3, 3, 0, 0) ON CONFLICT DO NOTHING;
INSERT INTO public.inventario (id, ubicacion_id, tipo_pipeta_id, cantidad_llenos, cantidad_vacios) VALUES (11, 2, 3, 8, 0) ON CONFLICT DO NOTHING;
INSERT INTO public.inventario (id, ubicacion_id, tipo_pipeta_id, cantidad_llenos, cantidad_vacios) VALUES (10, 6, 3, 3, 1) ON CONFLICT DO NOTHING;
INSERT INTO public.inventario (id, ubicacion_id, tipo_pipeta_id, cantidad_llenos, cantidad_vacios) VALUES (4, 1, 1, 13, 55) ON CONFLICT DO NOTHING;
INSERT INTO public.inventario (id, ubicacion_id, tipo_pipeta_id, cantidad_llenos, cantidad_vacios) VALUES (9, 6, 1, 27, 5) ON CONFLICT DO NOTHING;


--
-- Name: inventario_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.inventario_id_seq', 13, true);


--
-- Name: ubicaciones_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.ubicaciones_id_seq', 6, true);


--
-- PostgreSQL database dump complete
--

\unrestrict jyQWZrlqnNtBVY5sZ96NK9awAnQx4Wgn5CGOTHt1cSgOuW4MpKrHC65i6ULFN3L

