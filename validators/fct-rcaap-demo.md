# Demonstração de validação de metadados para a FCT/RCAAP

O perfil usa XML XOAI da colheita 6 de AREANDINA para mostrar como configurar e testar regras. O vocabulário de idiomas, os limites de comprimento e a exigência de orientador são exemplos para a sessão. [Perfil para importar](fct-rcaap-demo.json)

No editor de validadores, abra **FCT/RCAAP · Demonstração de validação de metadados**. Ao editar uma regra, abra o painel de teste, escolha o repositório **AREANDINA** e a colheita **6**. Cole o identificador OAI-PMH completo, procure o registo e carregue o XML.

| Registo da demonstração | Identificador OAI-PMH |
|---|---|
| Livro com editores | `oai:digitk.areandina.edu.co:areandina/3331` |
| Registo com o tipo controlado `doctoralThesis` | `oai:digitk.areandina.edu.co:areandina/3522` |
| Registo com o tipo controlado `bachelorThesis` | `oai:digitk.areandina.edu.co:areandina/3346` |

### Percurso sugerido

1. **Mostrar por que razão um livro cumpre.** Abra **Livros com autor ou editor** e carregue o livro. Teste primeiro só a condição. Em seguida, valide o XML. A condição identifica o livro e a expressão encontra três editores. O livro cumpre o requisito de autoria ou edição.
2. **Distinguir uma recomendação de um requisito.** Carregue o registo `/3522` em **Idioma no vocabulário de demonstração**. Veja as correspondências para identificar o valor `spa`. A lista inicial contém `pt`, `es` e `en`. Acrescente `spa` ao rascunho e volte a testar para ver a regra passar. Reponha a lista original para repetir a demonstração. Esta regra é recomendada. No mesmo registo, a regra obrigatória **Orientador em teses de mestrado ou doutoramento** aplica-se e falha por falta de orientador.
3. **Mostrar o que significa «Não se aplica».** Mantenha aberta a regra de orientador e carregue o registo `/3346`. Teste só a condição e depois a regra completa. A condição é falsa porque o tipo controlado é `bachelorThesis`. O registo continua a ser avaliado pelas restantes regras do perfil.

Para completar o percurso XPath, abra **Extensão do título principal**, **Formato da data bibliográfica** e **Um URI HTTP ou HTTPS**. A última regra exige exatamente um URI. Para estes três registos, o XML original e o publicado produziram os mesmos resultados. Com a configuração inicial, o livro e o registo de licenciatura são válidos e o registo com o tipo `doctoralThesis` é inválido.

### Como se chegou ao resultado

As quatro regras seguintes são recomendações. Abra **Testar esta regra** e use a colheita 6 de AREANDINA. O prefixo dos identificadores é `oai:digitk.areandina.edu.co:areandina/`.

| Regra | Registo e resultado a mostrar |
|---|---|
| **Título com autor ou editor** | Em `/3331`, abra **Como foi avaliada**. O título está preenchido. O ramo do autor não encontra valores e o ramo do editor encontra três nomes. O grupo `OR` é verdadeiro e a comparação do título completa o `AND`. |
| **Data de fim de embargo** | Em `/1000`, o valor de direitos não indica embargo, pelo que o ramo `NOT` é verdadeiro. Em `/3526`, um dos quatro valores de direitos indica embargo e nenhuma das três datas corresponde à expressão de fim de embargo. A regra falha. |
| **Título principal sem marcadores provisórios** | Em `/3331`, há um título principal e zero correspondências com a expressão que procura títulos provisórios. O critério **Exatamente zero** torna a comparação verdadeira. Para mostrar a situação inversa, experimente `dc.title.none=%'.+'` no rascunho do mesmo registo e volte a testar. Feche o rascunho sem guardar. |
| **Idioma do título e idioma declarado** | Esta regra usa o modo booleano de XPath. Em `/3522`, os códigos coincidem (`spa`). Em `/3331`, os códigos `es_ES` e `es` são diferentes. Em `/3526`, o título principal não tem código de idioma e a regra não se aplica. |

Para demonstrar uma mensagem de sintaxe, abra uma das três regras de expressão XOAI e introduza `NOT campoMalEscrito` no rascunho. Ao testar, o editor identifica `campoMalEscrito` na posição 5. Para demonstrar uma expressão regular inválida, experimente `dc.title.none=%'['`. Feche o rascunho sem guardar para conservar o exemplo.
