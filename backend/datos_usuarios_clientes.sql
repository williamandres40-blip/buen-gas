--
-- PostgreSQL database dump
--

\restrict 1zAPAf6vRJrntS8d7UMjA8cRi2CVSuJ4DZSaJaaWoOxXiURHrAipOgD7mUvvORM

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
-- Data for Name: clientes; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.clientes (id, nombre, direccion, telefono, saldo_cartera, barrio, es_distribuidor, observaciones) VALUES (3, 'William Andres Franco', 'Cra. 59c # 55-83', '3015318163', 0.00, 'Calatrava', false, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.clientes (id, nombre, direccion, telefono, saldo_cartera, barrio, es_distribuidor, observaciones) VALUES (6, 'Cajas y Empaques', 'cra 45 N76-98', '234567678', 0.00, 'el morro', true, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.clientes (id, nombre, direccion, telefono, saldo_cartera, barrio, es_distribuidor, observaciones) VALUES (5, 'paula andrea restrepo', 'cra 59c N55 -83', '3046026406', 0.00, 'Calatrava', true, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.clientes (id, nombre, direccion, telefono, saldo_cartera, barrio, es_distribuidor, observaciones) VALUES (1, 'Panadería El Trigal', 'Calle 10 # 43-20', '3001234567', 150000.00, '', false, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.clientes (id, nombre, direccion, telefono, saldo_cartera, barrio, es_distribuidor, observaciones) VALUES (4, 'William Andres Franco', 'Cra 53 N45-07', '3015318163', 0.00, 'Playa Rica', false, 'al frente de la asociación mutual playa rica en la carpa naranjada') ON CONFLICT DO NOTHING;


--
-- Data for Name: usuarios; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.usuarios (id, username, hashed_password, rol, ubicacion_id, estado, telefono, direccion, notas) VALUES (1, 'admin', '$2b$12$QBQh2bdo63SiAFjN7o.bs.oIV8Q9AMwW7TF2PgmuRI4b/K.06ty6O', 'ADMIN', NULL, 'DISPONIBLE', NULL, NULL, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.usuarios (id, username, hashed_password, rol, ubicacion_id, estado, telefono, direccion, notas) VALUES (3, 'juan_mensajero', '$2b$12$bESTaCeHoox5SgGKHpOvfOXpM2TdEn79icsa/NjOeN2E8OGktFh.W', 'MENSAJERO', 2, 'OCUPADO', '', '', '') ON CONFLICT DO NOTHING;
INSERT INTO public.usuarios (id, username, hashed_password, rol, ubicacion_id, estado, telefono, direccion, notas) VALUES (2, 'humberto', '$2b$12$x3QLokTvg4u58NrTFLhI7ub6s7rjbqMxtJfMeg.iFLA39/2Xyymn6', 'OPERARIO', 3, 'OCUPADO', NULL, NULL, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.usuarios (id, username, hashed_password, rol, ubicacion_id, estado, telefono, direccion, notas) VALUES (5, 'pepito perez', '$2b$12$36FseNFbQbjdpDC58SUOjObhX0Vbhi60u5WAyvXMAus8I5JM1NlT2', 'MENSAJERO', 3, 'DISPONIBLE', '', '', '') ON CONFLICT DO NOTHING;
INSERT INTO public.usuarios (id, username, hashed_password, rol, ubicacion_id, estado, telefono, direccion, notas) VALUES (4, 'mensajero1', '$2b$12$6v58QkFDW8EmOUYFPxF6ZeBdDSaaJL.h.BdwZ/Q0poidMtLHbAM42', 'MENSAJERO', 2, 'DISPONIBLE', '', '', '') ON CONFLICT DO NOTHING;
INSERT INTO public.usuarios (id, username, hashed_password, rol, ubicacion_id, estado, telefono, direccion, notas) VALUES (7, 'MATIAS HENAO_C1', '$2b$12$kDspyfyEyLIWDy2flClFrebM26gTRlVT2yNgQ8lfR/sqjwdKwHn9i', 'MENSAJERO', 6, 'DISPONIBLE', NULL, NULL, NULL) ON CONFLICT DO NOTHING;
INSERT INTO public.usuarios (id, username, hashed_password, rol, ubicacion_id, estado, telefono, direccion, notas) VALUES (6, 'santiago henao', '$2b$12$R69HI4n.pVV15EdXW1UfTOPJhYE3BlsGblcKoiCtRwfRZWMdNImHy', 'BODEGUERO', 4, 'DISPONIBLE', NULL, NULL, NULL) ON CONFLICT DO NOTHING;


--
-- Name: clientes_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.clientes_id_seq', 6, true);


--
-- Name: usuarios_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.usuarios_id_seq', 7, true);


--
-- PostgreSQL database dump complete
--

\unrestrict 1zAPAf6vRJrntS8d7UMjA8cRi2CVSuJ4DZSaJaaWoOxXiURHrAipOgD7mUvvORM

