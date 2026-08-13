# Conversa Viewer — Upper Iluminação

Página estática que mostra a conversa de um lead com o agente de IA, com os dados
do CRM na lateral. Réplica do viewer da Cardápio Web (`CW/conversa-viewer/`),
apontada para o Supabase da Upper.

**Uso:** `index.html?lead_id=<UUID>` — o `lead_id` é a PK da tabela `leads`.

## Arquivos

| Arquivo | O que é |
|---|---|
| `index.html` | O viewer. HTML único, sem build — abre no navegador ou sobe em qualquer host estático. |
| `supabase_rpc_conversa.sql` | A RPC `get_conversa_lead` + fechamento da RLS. **Rodar antes de publicar.** |

## Setup

1. Rodar `supabase_rpc_conversa.sql` no SQL Editor do projeto `hnhxbsidvubavionalep`.
   Ler o passo 0 antes de executar o passo 3 — ligar RLS quebra o agente se o n8n
   estiver usando a chave `anon` em vez da `service_role`.
2. Colar a anon key em `SUPABASE_ANON`, no topo do `<script type="module">`.
3. Abrir com um `lead_id` real e conferir chat + sidebar.

## Diferenças em relação ao viewer da CW

| | Cardápio Web | Upper Iluminação |
|---|---|---|
| Origem dos dados | `select` direto em `leads_conversa` | RPC `get_conversa_lead(p_lead_id)` |
| Exposição | anon key lê a tabela toda | anon key só consegue chamar a RPC, e ela exige o `lead_id` |
| Formato da linha | `[data] Ator: msg` | `[data - tipo] Ator: msg` — o tipo (`audio`, `imagem`, `documento`) vira selo próprio na bolha |
| Sidebar | Identificação · Status · BANT · Origem · Datas | Identificação · Status do agente · CRM · Datas · **Outros campos** |
| Cores | hex fixo no CSS | variáveis em `:root` (`--brand`, `--brand-2`, …) |

**"Outros campos"** renderiza automaticamente qualquer coluna que a tabela tenha e
este viewer não mapeie — rede de segurança para nenhuma coluna nova sumir em
silêncio quando o schema mudar.

## Colunas da tabela `leads` (conferidas no banco em 13/08/2026)

As 16: `lead_id` · `name` · `whatsapp` · `conversa` · `etapa_conversa` ·
`em_atendimento` · `break` · `created_by` · `agente` · `count_messages` ·
`followup_count` · `rd_deal_id` · `kommo_id` · `date_created` · `date_updated` ·
`last_assistant_updated`.

Não existe coluna de e-mail.

## ⚠️ A coluna `conversa` está corrompida na origem

Medido no lead `95d0edf6-b726-4cb5-bfac-a3001fe8bee7` (13/08/2026):

- 406.771 caracteres, **5.412 linhas — 17 únicas** (`count_messages` = 17)
- 4.095 linhas do ator `Comercial`, e **todas** têm como mensagem o histórico
  recolado: `[ts] Comercial :[ts] Lead: Boa noite`
- **nenhuma linha do `Comercial` contém a resposta real do agente**

O append do fluxo n8n de registro está gravando o histórico no lugar do output do
agente. Efeitos: a resposta da IA nunca é persistida, a coluna cresce de forma
quadrática, e o agente relê esse lixo a cada mensagem (custo de token).

**A correção é no workflow do n8n, não nesta página.** Enquanto não for corrigido,
o viewer aplica um paliativo em `limparConversa()`: descarta as linhas cuja
mensagem começa com `[dd/MM/aaaa` e as repetições exatas, e mostra no topo do chat
quantas linhas ocultou e por quê. Nada é escondido em silêncio; uma resposta real
do agente, se existir, passa pelo filtro intacta (coberto por teste).
