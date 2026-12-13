# Demonstração FCT/RCAAP · Transformar metadados com XPath

Abra **FCT/RCAAP · Demonstração de transformação de metadados** no editor de transformadores. As três regras atuam sobre campos diferentes. Durante a sessão, mostre primeiro os valores encontrados pelo XPath e só depois o XML resultante. [Perfil para importar](fct-rcaap-demo.json)

**Preparação.** Edite a regra indicada em cada exemplo e abra **Testar esta regra**. Escolha **AREANDINA**, recolha **6**. Cole o identificador OAI-PMH completo, clique em **Procurar**, escolha **Original recolhido** e clique em **Carregar XML**. Use **Ver correspondências** e depois **Transformar este XML**. Compare **XML de entrada** com **XML transformado**. Cada pré-visualização executa apenas a regra aberta sobre o XML carregado.

Os excertos abaixo mostram os elementos relevantes do XML XOAI. Os valores dos registos mantêm o idioma de origem.

## 1. Remover o Handle vazio

**Registo:** `oai:digitk.areandina.edu.co:areandina/1000`

Procure o elemento `others`. O seletor encontra **uma ocorrência** de `handle`. O campo existe, mas está vazio. Mostre o identificador OAI-PMH ao lado para que se veja exatamente o que a regra preserva.

**Antes**

```xml
<element name="others">
  <field name="handle"/>
  <field name="identifier">oai:digitk.areandina.edu.co:areandina/1000</field>
  <field name="lastModifyDate">2024-07-12T20:15:51Z</field>
</element>
```

**Depois**

```xml
<element name="others">
  <field name="identifier">oai:digitk.areandina.edu.co:areandina/1000</field>
  <field name="lastModifyDate">2024-07-12T20:15:51Z</field>
</element>
```

## 2. Eliminar assuntos ARMARC repetidos

**Registo:** `oai:digitk.areandina.edu.co:areandina/3943`

Procure `armarc`. Há **quatro ocorrências**. Peça aos participantes que identifiquem o termo repetido antes de executar a regra. O segundo e o quarto valores são iguais.

**Antes**

```xml
<element name="armarc">
  <field name="value">Análisis de mercadeo</field>
  <field name="value">Investigación de mercados</field>
  <field name="value">Mercadeo en internet</field>
  <field name="value">Investigación de mercados</field>
</element>
```

**Depois**

```xml
<element name="armarc">
  <field name="value">Análisis de mercadeo</field>
  <field name="value">Investigación de mercados</field>
  <field name="value">Mercadeo en internet</field>
</element>
```

Ficam **três termos distintos**, na ordem em que surgem pela primeira vez.

## 3. Conservar a primeira data de disponibilidade

**Registo:** `oai:digitk.areandina.edu.co:areandina/1000`

Procure `available` dentro de `dc.date`. Aqui os **dois valores são diferentes**. Esta regra ilustra uma decisão do perfil de demonstração: conservar a primeira ocorrência pela ordem do XML.

**Antes**

```xml
<element name="available">
  <field name="value">2018</field>
  <field name="value">2018-08-24T21:04:57Z</field>
</element>
```

**Depois**

```xml
<element name="available">
  <field name="value">2018</field>
</element>
```

A data de entrada (`accessioned`) mantém o valor `2018-08-24T21:04:57Z`, apesar de o mesmo texto ter sido removido de `available`. Para mostrar um caso sem alterações, teste esta regra no registo `/3943`: já tem uma única data de disponibilidade.

## Resultado do perfil completo

| Registo | Alterações após as três regras, pela ordem do perfil |
|---|---|
| `/1000` | Remove o Handle vazio e a segunda data de disponibilidade. |
| `/3943` | Remove o Handle vazio e a segunda ocorrência de «Investigación de mercados». |

Na recolha 6, o XML publicado coincide com o original nestes dois registos. O teste em Docker produziu os mesmos resultados nas duas versões. Uma segunda aplicação do perfil ao XML já transformado conservou o resultado.
