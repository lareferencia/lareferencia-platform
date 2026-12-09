# Demo de colecta con la interfaz V5

Demonstração da interface de administração da LA Referencia RC6 para a FCT/FCCN, com uma amostra de 1 000 registos públicos de Sapientia, da Universidade do Algarve.

A [versão HTML](index.html) inclui o guião completo, as expressões XPath e as capturas ampliáveis. Para a abrir localmente, descarregue esta pasta e abra `index.html`, mantendo a pasta `capturas` ao lado.

| Recolha #10 | Última validação |
| --- | ---: |
| Registos recolhidos em XOAI | 1 000 |
| Registos transformados | 1 000 |
| Aprovações na regra Handle em HTTPS | 998 |
| Aprovações na regra Publication Type (M) | 899 |
| Registos válidos no perfil completo | 0 |

## 1. Criar e recolher a fonte

Criámos a fonte **SAPIENTIA**, selecionámos `xoai` como prefixo de metadados e formato de armazenamento e associámos uma cópia do perfil **OpenAIRE 3.0**. Para fixar a dimensão da amostra, servimos os registos descarregados do [endpoint público de Sapientia](https://sapientia.ualg.pt/server/oai/request?verb=ListMetadataFormats) a partir de um endpoint OAI-PMH local.

![Fonte configurada com o prefixo e o formato XOAI](capturas/02-formatos-xoai.jpg)

[Alta da fonte](capturas/01-nova-fonte.jpg) · [Perfil OpenAIRE 3.0](capturas/03-perfil-openaire.jpg) · [Executar a recolha](capturas/04-executar-recolha.jpg) · [Recolha concluída](capturas/05-recolha-1000.jpg)

## 2. Criar e testar a regra XPath

Adicionámos a regra opcional **Handle do recurso em HTTPS**. A condição verifica se o XML contém um Handle do domínio `hdl.handle.net`. Quando se aplica, a regra exige pelo menos uma correspondência em HTTPS. O critério HTTPS foi escolhido para demonstrar a seleção e a aplicação condicional por XPath previstas em T2.1 e T2.5.

No editor, carregámos o XML original do registo `oai:sapientia.ualg.pt:10400.1/28877`. A condição foi verdadeira e a verificação encontrou zero correspondências em HTTPS.

![Resultado da regra XPath ao avaliar o XML original](capturas/08b-validacao-original.jpg)

[Catálogo de regras](capturas/06-catalogo-xpath.jpg) · [Configuração XPath](capturas/07-configuracao-xpath.jpg) · [XML original carregado](capturas/08a-registo-e-xml.jpg)

## 3. Criar e testar o transformador

Configurámos a substituição de `http://hdl.handle.net/` por `https://hdl.handle.net/` no campo `dc.identifier.uri.none`. O painel de teste mostrou o valor antes e depois e as diferenças no XML.

![Valor do Handle antes e depois da transformação](capturas/10-diferencas-xml.jpg)

[Configuração da substituição](capturas/09-regra-transformacao.jpg) · [Associação dos perfis à fonte](capturas/11-perfis-associados.jpg)

## 4. Executar os perfis e analisar o diagnóstico

Ativámos o diagnóstico detalhado e executámos **Validar e transformar**. Antes do mapeamento de tipos, nenhum registo passou a regra obrigatória **Publication Type (M)**. O relatório registou 522 ocorrências inválidas de `journal article` e 278 de `master thesis`.

![Ocorrências inválidas na regra Publication Type](capturas/14-ocorrencias-tipo-publicacao.jpg)

No detalhe de `/28877`, a regra HTTPS ficou aprovada e o perfil completo assinalou cinco regras incumpridas. Ao repetir o teste com o XML resultante, a regra XPath encontrou uma correspondência, `https://hdl.handle.net/10400.1/28877`.

![A regra XPath aprova o Handle no XML publicado](capturas/16b-validacao-publicado.jpg)

[Ativar ocorrências](capturas/12a-ativar-ocorrencias.jpg) · [Executar validação](capturas/12-executar-validacao.jpg) · [Resumo](capturas/13-resumo-validacao.jpg) · [Detalhe do registo](capturas/15a-detalhe-28877.jpg) · [Regra aprovada](capturas/15b-regra-aprovada.jpg) · [XML resultante de /28877](capturas/16a-xml-publicado.jpg) · [Segundo registo, /9261](capturas/17-segundo-registo-9261.jpg)

## 5. Normalizar os tipos de publicação para OpenAIRE 3.0

Adicionámos ao mesmo transformador uma regra de **Tradução de conteúdo de campo**, com origem em `dc.type.*` e destino em `dc.type.none`. Ativámos **Substituir Ocorrência?** e configurámos seis correspondências exatas para os valores aceites pelo perfil.

![Seis mapeamentos para os termos OpenAIRE 3.0](capturas/19b-mapeamentos-openaire.jpg)

Antes de guardar, testámos a regra com o XML original de `/28877`. O painel mostrou a substituição de `journal article` por `info:eu-repo/semantics/article` e as diferenças no XML.

![Diferenças no XML após a normalização do tipo](capturas/20-diferencas-tipo-publicacao.jpg)

Após guardar e executar novamente **Validar e transformar**, a regra **Publication Type (M)** ficou com **899 aprovações e 101 incumprimentos**. O detalhe de `/28877` mostra o tipo aprovado com uma ocorrência válida. O registo continua inválido no perfil completo, com quatro regras incumpridas.

![Casuística da regra Publication Type depois do mapeamento](capturas/22-ocorrencias-apos-mapeamento.jpg)

[Catálogo de regras](capturas/18-catalogo-traducao.jpg) · [Campos e opções](capturas/19a-campos-tipo-publicacao.jpg) · [Resultados da regra](capturas/21-diagnostico-tipo-aprovado.jpg) · [Tipo aprovado no registo /28877](capturas/23-registo-tipo-aprovado.jpg)
