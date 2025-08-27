# M.E.S.A. - Organizador de Arquivos (Guia Rápido)

Este organizador move e renomeia arquivos do `00_Inbox` para as pastas corretas, criando nomes padronizados. Funciona em qualquer pasta (portátil).


## Como usar (passo a passo)

1) Abra o arquivo `iniciar_organizador.bat` (duplo clique).
   - Aparece um menu simples com as opções.

2) Siga a ordem recomendada:
   - Preflight (1): Verifica o que existe no Inbox. Não muda nada.
   - Preview (2): Mostra o que seria feito (gera um CSV). Não move nada.
   - Aplicar (3): Executa a organização (move e renomeia).
   - Desfazer (4 ou 5): Reverte a última organização aplicada, se necessário.

3) Os relatórios ficam em `80_Compartilhado/logs/`:
   - `preflight_*.txt`: diagnóstico do Inbox.
   - `organizar_PREVIEW_*.csv`: simulação.
   - `organizar_APPLY_*.csv`: execução real (usado para desfazer).
   - `catalogue.jsonl`: catálogo de itens com metadados.

## Configuração Universal

O sistema agora utiliza um arquivo externo de configuração chamado `config.json`.

- Edite o arquivo `config.json` para personalizar áreas, projetos, seções, regras e destinos conforme sua necessidade.
- Exemplos genéricos já estão incluídos, mas você pode remover, adicionar ou modificar conforme seu perfil (professor, estudante, profissional, etc).
- Se o arquivo não existir, o script irá avisar e não funcionará até que seja criado.

### Como personalizar

1. Abra o arquivo `config.json` no editor de texto.
2. Altere ou adicione seus próprios projetos, áreas, seções e regras.
3. Salve e execute normalmente.

## Dúvidas comuns

- Onde coloco os arquivos?
  - Coloque tudo em `00_Inbox`. Subpastas são permitidas.

- O que é "PhotoSmart"?
  - Ao renomear fotos `.jpg/.jpeg`, tentamos usar a data da foto (EXIF) quando for mais antiga que a data do arquivo.

- O que é o "MDN" que aparece no catálogo?
  - É um código de classificação (grupo.projeto.seção.tipo) para buscas e relatórios.

- Posso mover a pasta inteira para outro lugar?
  - Sim. Os scripts usam caminhos relativos e continuam funcionando.

## Problemas e soluções

- Mensagem "Arquivo de configuração não encontrado":
  - Crie ou copie um arquivo `config.json` na mesma pasta dos scripts.

- Mensagem "Inbox nao encontrada":
  - Certifique-se que existe a pasta `00_Inbox` na mesma pasta dos scripts.

- "VS Code não encontrado" ao usar a opção 8 do menu:
  - Instale o VS Code ou abra manualmente.

- Arquivos com caminho muito longo não movem:
  - O script já tenta lidar com “long path”. Se ainda falhar, mova para uma pasta mais próxima da raiz e tente novamente.

## Avançado (opcional)

- Todas as regras e destinos estão agora em `config.json`.
- Edite conforme sua necessidade, sem alterar o script principal.
- Para diferentes perfis, crie diferentes arquivos de configuração e troque conforme o uso.

---

Feito para ser simples e seguro: sempre rode o Preview antes de Aplicar.
