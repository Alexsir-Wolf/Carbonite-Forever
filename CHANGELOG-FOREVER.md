# Carbonite-Forever

O Carbonite-Forever é a edição não oficial do Carbonite para o World of Warcraft: Forever. Veja o [README](https://github.com/Alexsir-Wolf/Carbonite-Forever#readme) para saber o que o addon faz e como instalar.

## Em desenvolvimento

### Melhorias
- **Carbonite em espanhol:** com o jogo em espanhol, da Espanha ou da América Latina, o Carbonite aparece inteiro em espanhol. Antes faltavam 617 textos, um terço da interface, que apareciam em inglês: o assistente de configuração, o radar, as rotas das masmorras, a Jornada, os destinos e a maior parte das opções novas. Os textos antigos foram revisados com os termos do próprio jogo (JcJ, PE, hermandad, banda). Os nomes de zonas, voos, ervas, minérios, masmorras e chefes são os que cada cliente usa, incluindo as zonas novas do Forever; alguns chefes novos continuam em inglês, porque ainda não têm nome oficial conhecido em espanhol. Com isso, o Carbonite reconhece a coleta de ervas e minérios e as falas dos guardas também em espanhol. As distâncias aparecem em metros, como no resto do jogo, e `/carb ayuda` lista os comandos. A tradução ainda não foi revisada por alguém que fale espanhol como primeira língua: avise se algo soar estranho.
- **Carbonite junto com o DaylightUI:** os dois addons disputavam o minimapa e mostravam dois rastreadores de missões. Com o minimapa combinado ao mapa do Carbonite, o painel do DaylightUI agora aparece sem o minimapa, e a configuração dele não é alterada. Com o minimapa separado, ele e os botões ficam com o DaylightUI. Na primeira vez com os dois rastreadores na tela, o assistente pergunta qual fica: o Monitor de missões ou o do DaylightUI. Depois dá para trocar em Opções > Missões, em "Rastreador de missões na tela". Se o rastreador do DaylightUI for desligado ou o addon for removido, o Monitor volta sozinho.
- **Tema DaylightUI:** com o DaylightUI ativo, as opções de Aparência e o assistente oferecem o tema "DaylightUI". As janelas, os menus e os diálogos do Carbonite passam a usar a borda, as cores, a opacidade e a fonte que você escolheu no DaylightUI, e acompanham o que você mudar lá, sem recarregar. Ninguém muda de tema sozinho. Se o DaylightUI for desativado, o Carbonite usa o tema Blizzard e volta ao seu quando ele for ativado de novo.

### Correções
- **Monitor de missões que reaparecia:** com a opção de esconder o Monitor em raide ligada, um Monitor que você tinha escondido voltava a cada mudança no grupo. Agora ele continua escondido.
- **Radar que não via inimigos sem PvP:** alguns jogadores da outra facção passavam por perto sem aparecer no radar e só entravam na lista depois de um clique. Com o PvP desligado, eles não podem ser atacados, e o jogo mostra a placa de nome deles com as dos jogadores aliados, que vêm desligadas. Agora, enquanto o radar lista os inimigos sem PvP, o Carbonite liga também as placas dos jogadores aliados, só com o nome, e o radar passa a ver esses inimigos. Quem já usa as placas de aliados não tem o estilo trocado. Ao desligar o radar, a opção "Mostrar as placas dos inimigos fora de combate" ou a opção "Mostrar inimigos sem PvP", as suas configurações de placas voltam.

## v1.7.1

### Correções
- **Tecla L com um toque:** às vezes era preciso apertar L duas vezes para abrir o diário de missões do Carbonite. Depois de fechar o diário pelo X, o primeiro L não fazia nada. Agora o L abre o diário fechado e fecha o aberto com um toque só. "Mostrar missão", no menu do Monitor e dos ícones do mapa, abre o diário na missão sem fechá-lo quando ele já está aberto.

## v1.7.0

### Melhorias
- **Mapa mais leve quando parado:** com o mapa parado, o Carbonite recolocava todos os ícones na tela a cada atualização, mesmo sem nada ter mudado, e isso era a maior parte do custo do mapa. Agora os ícones que não mudaram ficam como estão, e só as camadas que mudaram são redesenhadas. Ao arrastar, dar zoom ou andar, tudo é redesenhado como antes. A rota, a seta e os caminhos não mudam. Para comparar, `/carb debug mapretain` desliga e religa o recurso até sair do jogo.
- **Configuração inicial sem repetir:** a configuração inicial abre de novo a cada versão nova do addon, para mostrar as perguntas novas. Na última página, o botão "Não exibir novamente" a encerra de vez: ela não abre mais sozinha, nem nas próximas versões. O `/carb init` continua abrindo.
- **Zonas novas no mapa:** com o MapUtils instalado, Guilnéas aparece no mapa dos Reinos do Leste, ao sul da Floresta de Pinhaprata, com as imagens do MapUtils. No mapa mundial, o Monte Hyjal, Shen'dralas, as Sendas do Rio e a Ilha de Zefras passam a ser escolhidos pela forma da zona ao passar o mouse, e não mais por um retângulo no meio dela. O Guia ganha as estalagens e as caixas de correio do Monte Hyjal e a estalagem, a forja e a bigorna de Shen'dralas, com dados do QuestieDB que ainda não foram conferidos no jogo. A Ilha de Zefras continua sem mestre de voo: não há nenhum no jogo.

### Correções
- **Mapas das masmorras novas com rota:** City of Dalaran, A Cidade Afogada, Fortaleza de Krol'Dok, Prisão de Alcaz, Sítio de Escavação, Ruínas de Lordaeron, Salão dos Thanes e O Terraço do Moldador aparecem com o mapa desenhado do MapUtils, no mesmo estilo das outras masmorras, em vez das fotos do minimapa com faixas pretas. O andar dos Esgotos de Dalaran, que ficava todo preto, ganha mapa, e os pinos de missão do MapUtils aparecem também em Dalaran, Lordaeron, Escavação e Thanes. Sem o MapUtils, continuam as fotos do minimapa.
- **Radar que só avisava ao clicar no inimigo:** o radar só enxerga os inimigos que o jogo entrega ao addon: placas de nome, alvo, foco e mouse. Com "Sempre mostrar placas de nome" desligado, as placas dos inimigos só aparecem em combate, e fora dele o radar só via o inimigo quando você clicava nele. Agora, com o radar ligado, o Carbonite mostra as placas dos inimigos também fora de combate e usa o maior alcance que o jogo aceitar. As placas dos monstros também ficam visíveis. Ao desligar o radar, ou a nova opção "Mostrar as placas dos inimigos fora de combate", as suas configurações de placas voltam. Em combate, a troca espera o combate acabar. Com a opção desligada, a janela do radar avisa quando ele só vê o alvo e o mouse.
- **Sons de missão concluída:** em Opções > Missões > Opções de som, só o primeiro som tocava. Os outros, como a voz do Peão orc ("Serviço feito!"), usavam caminhos de arquivo que o jogo não aceita mais. Agora todos tocam, tanto no teste da caixa quanto ao concluir a missão.
- **Erros em campo de batalha:** durante a partida, o jogo esconde os números do placar. O Carbonite fazia contas com eles a cada atualização do placar, o que podia encher a tela de erros. Agora ele lê só a sua linha do placar, pela API nova do jogo, e mantém os números enquanto estiverem escondidos. O resumo no chat ("Mostrar estatísticas") segue funcionando, sem a sua posição quando ela não pode ser lida. No mapa, o tooltip de um membro do grupo deixa de mostrar a vida quando o jogo a esconde, em vez de dar erro.
- **Progresso das missões no chat do grupo:** em grupo, o Carbonite mandava avisos de missões para o chat a todo momento e, ao mudar de zona, o progresso de quase todas as missões de uma vez. O diário de missões muda de ordem ao mudar de zona, e o Carbonite comparava cada objetivo com o de outra missão. Agora ele confere a missão e só avisa quando você conclui um objetivo (ou a cada tantos itens, se você escolher em "Anunciar após número de mudanças"). A opção desses avisos, "Anunciar Mudanças de Missões", passa a vir desligada. A opção "Compartilhar Progresso de Missões" não escreve no chat: só troca dados com quem também usa o Carbonite.
- **Ícones do minimapa soltos na tela:** com o minimapa do jogo dentro do mapa do Carbonite, fechar o mapa grande em combate deixava os ícones do minimapa (coleta, missões e rastreamento) soltos no meio da tela até o fim do combate. A correção da v1.3.1 usava funções que o Forever não tem. Agora, enquanto o mapa está fechado em combate, os ícones encolhem até sumir e depois voltam ao tamanho escolhido no Modo de Edição.
- **HUD em voo apontava para o destino final:** em voos para pontos novos do Forever, como Rog'mar, em Sendas do Rio, o HUD seguia mostrando o destino final da rota, com um tempo calculado pela velocidade do grifo. O Carbonite procurava o ponto de pouso pelo nome, e o nome em português desses pontos não estava nas traduções. Agora, quando o nome não bate, ele acha o pouso pelo lugar do ponto no mapa de voo, em qualquer idioma: o HUD mostra o ponto de pouso e o tempo que falta para pousar, e a rota volta a usar esses voos. Em voo sem pouso conhecido, o HUD não mostra tempo.
- **Tempo do HUD em minutos e segundos:** o tempo até o alvo aparecia em minutos com casa decimal ("2.3 min"). Agora aparece como "45 s" ou "2 min 18 s" e, a partir de 10 minutos, só em minutos.
- **Nomes do jogo em português:** quatro partes do Carbonite comparavam o texto do jogo com nomes em inglês e não funcionavam no jogo em português. Agora buscam no idioma do jogo. O Monitor de missões passa a mostrar o "+" das missões de elite e o "R" das de raide ("21+"). Ao pedir o caminho a um guarda, o banco, a estalagem, a casa de leilões e o mestre de voo também marcam o NPC no mapa. A janela Info de combate volta a mostrar o XP ganho. A coleta grava a Boquinha-do-inverno e os veios cobertos de gosma, que não eram gravados nem em inglês.
- **Busca do diário de missões:** o campo "Buscar..." ocupava a janela toda, também sobre os detalhes da missão, mas só filtra a lista. Agora tem a largura da lista e fica logo acima dela, e os detalhes começam no topo, ao lado da busca. Nas abas Histórico, Banco de dados e Jogador, e com os detalhes embaixo da lista, a busca continua com a largura toda.
- **O botão do radar desliga o radar:** o botão do radar na barra do mapa (a mira vermelha) só abria e fechava a janela, e o radar continuava ligado: o próximo inimigo tocava o som, escrevia o aviso na tela e reabria a janela. Agora o botão liga e desliga o radar inteiro, como a opção "Ligar o radar de inimigos". Desligado, não há som, aviso nem janela. O botão aceso mostra que o radar está ligado, e a dica diz o estado. Ligar pelo botão também abre a janela. O menu do botão do minimapa e o `/carb radar` continuam abrindo e fechando a janela; abrir a janela com o radar desligado o liga.
- **QuestieDB pelo jeito novo:** o Carbonite passa a pedir o QuestieDB pela função `GetLibQuestieDB`, como o QuestieDB pede desde a versão 1.1.12. A variável antiga, `LibQuestieDB`, vai sair numa próxima versão do QuestieDB, que antes vai avisar no chat quais addons ainda a usam. Com a mudança, as missões que vêm do QuestieDB continuam funcionando quando isso acontecer, e o Carbonite não aparece no aviso. Com um QuestieDB anterior ao 1.1.12, nada muda.
- **Missões indisponíveis no mapa:** com "Quem dá missões: só as disponíveis" ligado, o mapa mostrava missões que o personagem ainda não podia pegar e missões que ele já tinha feito. O Carbonite só sabia que a missão estava feita pelo histórico dele, que fica incompleto quando a pergunta "buscar as missões concluídas no servidor" não foi aceita. Agora pergunta ao próprio jogo. Com o QuestieDB instalado, também segue os pré-requisitos dele, como o Questie: basta uma de várias missões anteriores, ou é preciso concluir todas as de um grupo. A missão também some quando a seguinte da cadeia já foi feita ou está no diário, e quando o personagem não tem o nível mínimo que o QuestieDB pede.

## v1.6.0

### Melhorias
- **Radar de inimigos:** o radar de jogadores inimigos do Carbonite oficial voltou. A janela "Radar", pequena e translúcida como o Monitor de missões para não tapar o jogo, lista só os nomes dos inimigos por perto, na cor da classe; quem sai de vista fica em cinza. Com o mouse sobre um nome, um pop-up mostra nível, raça, classe, guilda, PvP ativo ou desativado e há quanto tempo o jogador foi visto. Quando chega um inimigo novo, o aviso aparece no meio da tela, como um aviso de raide, e toca um som. Vários inimigos de uma vez geram um aviso só. O radar vê os jogadores que o jogo mostra: placas de nome, alvo, foco, mouseover e o alvo do grupo. Por isso, as placas de nome dos inimigos precisam estar ligadas para ver mais longe. Em campo de batalha e arena ele descansa, e em santuário não avisa. Abre pelo botão do radar na barra do mapa (a mira vermelha), pelo `/carb radar`, pelo menu do botão do minimapa ou sozinho com o primeiro aviso. Em Opções > Radar de inimigos dá para desligar o aviso na tela, o som ou os inimigos sem PvP.
- **Barra do mapa mais enxuta:** saíram os botões Combate, que não fazia nada, e Notas. A janela de Notas continua no menu do botão do minimapa.
- **Barra do minimapa na base:** no minimapa, os botões do mapa (aproximar, afastar, guia, radar, HandyNotes e os outros) saíram de cima do mapa. Agora ficam numa faixa própria na base da janela, na cor da faixa do título do tema escolhido. No tema Blizzard, a base da janela vira uma faixa igual à do título, com o mesmo metal, e os botões ficam dentro dela. Em cima do mapa, o minimapa do jogo pegava os cliques, e os botões só respondiam na borda de baixo. No mapa grande, nada muda.
- **Limpeza:** saíram cerca de 50 arquivos de código que nada usava e alguns itens que não faziam nada: "Mostrar Chefes de Raide da Instância" no menu do mapa e o tamanho deles nas opções, "Mostrar Áreas de Arqueologia" e a transparência delas (o Forever não tem arqueologia), a opção "Ativar Canal Global", que só levava a versão, e os comandos `/carb com`, `/carb debug comt`, `skyriding` e `unitc`. O addon carrega um pouco menos de código ao entrar no jogo.

### Removido
- **Janela de Eventos:** saiu a janela "Eventos", com o botão na barra do mapa, o item "Mostrar Eventos" no menu do botão do minimapa, o "Alternar Eventos" do LDB e o comando `/carb events`. Com ela saíram os ícones de abates e mortes no mapa ("Mostrar Ícones de Abates") e os marcadores de morte das opções do Info. A coleta de ervas, minérios e madeira continua sendo gravada no mapa como antes. O resumo ao sair de um campo de batalha ou arena agora fica na Jornada, no filtro "Campos de batalha". A lista antiga de eventos de cada personagem é apagada no primeiro login.
- **Missões de mundo no Forever:** o Forever não tem missões de mundo, e o addon não carrega mais a lista delas. As ofertas de missão no mapa continuam.
- **Câmera e grifos:** saíram as opções "Forçar Distância Máxima da Câmera" e "Esconder Gráficos de Grifo da Barra de Ação". A distância da câmera fica como está no jogo, e os grifos voltam a aparecer para quem os tinha escondido.
- **Tela de abertura:** saíram a imagem e o som do Carbonite ao entrar no jogo ("Mostrar Gráfico de Login" e "Tocar Som de Login") e o comando `/carb splash`.

## v1.5.18

### Correções
- **Erro em loop nos campos de batalha:** na Ravina Brado Guerreiro, sempre que alguém pegava a bandeira, o mapa usava uma função que não existe mais no jogo e gerava cerca de 1.000 erros por minuto. Agora a bandeira aparece no mapa com a posição e o ícone do jogo, sem erro, e só uma vez.
- **Ervas e minérios do GatherLite repetidos no mapa:** o banco embutido do GatherLite traz o mesmo ponto várias vezes, a poucos milésimos de distância, e o mapa mostrava dois ou três ícones iguais empilhados (em Sendas do Rio, quase metade dos ícones). O Carbonite agora junta os pontos do mesmo recurso que o próprio GatherLite considera o mesmo nó e desenha um ícone só. Recursos diferentes no mesmo lugar continuam com um ícone cada.

## v1.5.17

### Melhorias
- **Minimapa sobre a planta da masmorra:** na janela acoplada, o minimapa ao vivo no canto da planta ficou redondo, com um anel nas cores do tema, e não se confunde mais com ela. No mapa grande, ele fica na moldura do tema, e o painel de chefes ganhou a mesma moldura, que o separa da planta.

### Correções
- **Desempenho com missões no mapa:** com muitas missões e "Mostrar missões no mapa" ligado, o addon gastava processador demais e travava o jogo por um instante a cada 10 segundos. Agora os pontos de missão são refeitos só quando algo muda, bem mais rápido, e o que está fora da tela não é mais desenhado.
- **Desempenho com muitos ícones no mapa:** a cada desenho, cada ícone perguntava ao jogo várias vezes se o mapa era de masmorra. Com centenas de pontos de addons como GatherLite, HandyNotes e RareScanner, o mapa grande ficava pesado. Agora a pergunta é feita uma vez por desenho, e o desenho do mapa ficou cerca de 75% mais leve.
- **Janela de diagnóstico:** abre, mostra as dicas e exporta o relatório sem erro de Lua.
- **Ícones do RareScanner 1.60:** raros, baús e eventos apareciam como blocos com vários desenhos. Agora mostram o próprio ícone, e os locais de surgimento usam a cor certa.
- **Minimapa ao vivo em Krol'dok:** na Fortaleza de Krol'Dok, o jogo informa o mapa do continente em vez de nenhum, e o Carbonite mostrava os Reinos do Leste com o minimapa pequeno. Agora ela abre como as outras masmorras sem mapa: minimapa ao vivo, nome da masmorra no título e, com a planta aberta, o minimapa no canto.
- **Minimapa sob os chefes no M:** numa masmorra sem mapa, ao voltar da janela acoplada para o mapa grande, o minimapa ia para o canto da planta e deixava vazio o quadro embaixo da lista de chefes. Agora ele volta para o quadro.

## v1.5.16

### Melhorias
- **Escolha de quem faz a rota:** na configuração inicial, a página "Quem guia você até o destino?" agora vale para um só. Ao escolher o Carbonite ou o TomTom, as rotas do Shortest Path Forever são desligadas; ao escolher o Shortest Path Forever, são ligadas de novo. A troca também pode ser feita em Opções > HUD de Rastreamento e pede para recarregar.
- **Comando da configuração inicial:** agora é `/carb init`. O antigo `/carb assistente` continua funcionando.

### Correções
- **Ícones do RareScanner:** ficam com o mesmo tamanho na tela em qualquer zoom, como os do HandyNotes e do Questie. O tamanho continua nos ajustes da integração.
- **Shortest Path Forever como guia:** o mapa do Carbonite volta a mostrar a linha da rota, com as etapas planejadas pelo Shortest Path Forever. O waypoint 3D fica só com ele, e os destinos do Carbonite não mudam mais sozinhos nas rotas com várias paradas. A missão também não perde mais o destino e a área no mapa quando o Shortest Path Forever encerra, troca ou conclui a rota.
- **Uma rota só:** com o Shortest Path Forever instalado, aparece só a rota de quem você escolheu como guia. Com ele, o Carbonite não completa mais a linha com o próprio caminho nem a repete no minimapa integrado. Com o Carbonite, o pino 3D não é colocado se o Shortest Path Forever for criar uma rota a partir dele.
- **Pedaço de linha solto no mapa:** se um erro interrompia o desenho do mapa, o final de uma rota antiga podia ficar preso na tela. Agora ele é apagado no desenho seguinte.
- **Destino da missão:** quando resta um só objetivo e o ponto do jogo está mais perto que o do catálogo, a rota vai até ele. Nas zonas novas, ela podia levar para fora da área da missão.
- **Planta da masmorra na janela acoplada:** a planta abre sozinha também com o mapa acoplado, não só com o mapa maximizado (M), e o minimapa ao vivo fica no canto. Para voltar ao minimapa grande, feche a planta; isso vale só para aquela janela, até a próxima masmorra.

## v1.5.15

### Melhorias
- **Ícones do MapNotes separados por padrão:** o MapNotes vem com a opção "MapNotes +", que junta num ícone só os serviços de cada vila. Agora o Carbonite desliga essa opção uma vez em cada personagem, no login, e o mapa mostra um ícone por serviço, no lugar do NPC. Quem preferir o ícone unificado pode religar em `/mno` → Zonas, e a escolha é mantida.

### Correções
- **Opções dos plugins do HandyNotes:** mudar uma opção de um plugin, como desligar o "MapNotes +" que junta serviços próximos num ícone só, não mudava o mapa do Carbonite até trocar de zona ou dar `/reload`. Agora o mapa se atualiza na hora.

## v1.5.14

### Correções
- **Dois quadros na área da missão:** no local de uma missão rastreada apareciam dois quadros pintados, o azul do jogo e o cinza do Carbonite. Agora, quando o jogo mostra a área da missão, o Carbonite não desenha a dele; os marcadores numerados continuam. Missões sem área do jogo, ou com essa opção desligada no menu do mapa, continuam com o quadro do Carbonite.
- **Rota da missão no voo:** durante o voo a linha ia reta do personagem até a missão. Agora ela vai em amarelo até o ponto de pouso, com o ícone do pouso, e de lá segue até a missão.

## v1.5.13

### Correções
- **Tooltip duplicado no minimapa:** com o rastreamento de ervas ou minérios ligado, passar o mouse num ponto do minimapa integrado mostrava dois tooltips sobrepostos, o do Carbonite e o do jogo. Agora aparece só o do Carbonite, com o nome, a profissão e a origem. Nos pontos que só o jogo conhece, como os do rastreamento de caçador, o tooltip do jogo continua.

## v1.5.12

### Correções
- **Ícones do HandyNotes e do Questie:** ficam com o mesmo tamanho na tela em qualquer zoom, como nos próprios addons. Antes cresciam junto com o zoom e cobriam o mapa ampliado. O tamanho continua nos ajustes de cada integração.
- **Planta da masmorra ao entrar:** se o addon da masmorra ou os dados das rotas demoravam a responder na entrada, a planta não abria e era preciso escolher a masmorra à mão. Agora, com o mapa aberto dentro da instância, o Carbonite procura de novo a cada 2 segundos até reconhecer a masmorra.
- **Uma rota só na planta:** a planta desenha apenas o caminho principal da rota escolhida. Os caminhos laterais, que pareciam outra rota, aparecem só no editor de rotas.

## v1.5.11

### Correções
- **Dock do minimapa:** os pontos que o RestedXP, o GatherLite e outros addons com a HereBeDragons desenham no minimapa não entram mais no Dock de botões. Antes cada ponto ganhava uma célula, e a grade enchia de ícones; agora eles ficam no minimapa e o Dock mostra só os botões.

## v1.5.10

### Correções
- **Ícones do MapNotes no mapa:** no modo MapNotes do assistente, cada vila mostrava um único ícone "MN" no lugar dos treinadores e serviços, porque o MapNotes junta esses pontos no mapa da zona. Ao escolher MapNotes (ou concluir o assistente com ele escolhido), o Carbonite desliga a opção "MapNotes +" do MapNotes, e cada personagem volta a ter o próprio ícone. A opção é do MapNotes, então o mapa-múndi do jogo também passa a mostrar os ícones separados.

## v1.5.9

### Novidades
- **Diário de missões, aba Atual:** uma caixa no topo da coluna de seleção acompanha ou deixa de acompanhar todas as missões de uma vez, e cada caixa de seleção mostra um tooltip com o que faz. Ao lado de cada caixa há uma lixeira que abandona a missão depois de uma confirmação no visual do tema.

### Correções
- **Rota acompanha o jogador:** a linha da rota deixa de voltar às curvas que o jogador já passou (o "V" atrás do personagem); os trechos já andados saem da linha na hora, sem esperar o recálculo da rota.
- **Ver mapa do Diário de Masmorras:** o botão Ver mapa do ForeverDungeonJournal abre o mapa grande do Carbonite centralizado no local da missão, com o local marcado como alvo. Antes o mapa do Carbonite abria e fechava na zona do jogador e o mapa do jogo piscava na tela.

## v1.5.8

### Correções
- **Área de missão no mapa:** a área azul do objetivo de uma missão rastreada é desenhada no mapa da própria missão, não no da zona exibida, e some ao desmarcar a missão mesmo com outra rota ativa.

## v1.5.7

### Correções
- **Rota pela Ilha de Zefra:** com o caminho a pé do Shortest Path Forever, a rota até um alvo próximo não vai mais até a Ilha de Zefra e volta. Alguns pontos do caminho vinham num mapa que o Carbonite não conhecia e caíam na origem do mundo; agora eles são recolocados no mapa do trecho, e a rota segue as curvas do terreno.

## v1.5.6

### Correções
- **Círculo claro no minimapa:** no minimapa integrado ao mapa, o anel claro que o jogo desenha em volta da área de missão não aparece mais por cima da área do Carbonite. Ele ficava visível com um rastreamento ligado, quando o minimapa passa a usar opacidade cheia. Nos modos acoplado e Blizzard o anel continua.

## v1.5.5

### Correções
- **Tooltip dos pontos de rastreamento no minimapa:** no minimapa integrado ao mapa, passar o mouse num ponto de Rastrear Feras, Humanoides e afins mostra o nome da criatura, como no minimapa do jogo. O Carbonite substituía os scripts de passar o mouse do minimapa em vez de rodar junto com eles.

## v1.5.4

### Correções
- **Rastreamento de caçador no minimapa:** com Rastrear Feras, Humanoides, Mortos-vivos e os demais rastreamentos de caçador ligados, os pontos voltam a aparecer no minimapa integrado ao mapa, como os de ervas e minérios. Vale também para Rastrear Humanoides do druida, Sentir Mortos-vivos do paladino e Sentir Demônios do bruxo. As opções de transparência, escala dos ícones e terreno passam a valer para esses rastreamentos.

## v1.5.3

### Correções
- **Tooltip dos pontos de erva e minério no minimapa:** com Encontrar Ervas ou Encontrar Minérios ligado, passar o mouse num ponto amarelo do jogo ou num ícone do GatherLite mostra o nome do nó e a perícia. O jogo não dá tooltip aos próprios pontos; o nome vem do nó do GatherLite mais perto.

## v1.5.2

### Correções
- **Desmarcar missão no Monitor:** clicar de novo no "..." do título de uma missão rastreada volta a desmarcá-la, e a rota sai do minimapa. Com a seta do jogo escondida, o segundo clique não chegava a desmarcar.

## v1.5.1

### Correções
- **Tooltip dos pontos de coleta:** com Encontrar Ervas ou Encontrar Minérios ligado, passar o mouse num ponto de erva ou minério do Carbonite no mapa volta a mostrar o nome e a perícia. O minimapa integrado ficava por cima dos pontos e pegava o mouse.

### Conhecido
- Ainda não testado no jogo.

## v1.5.0

### Novidades
- **Rotas das masmorras:** nas 41 masmorras e raides do Forever (as novas incluídas), a planta mostra a rota curada andar por andar, com caminhos laterais, chefes opcionais e raros, notas e ligações entre andares. O painel de chefes segue a ordem da rota, e os chefes se marcam sozinhos pelo fim do encontro.
- **Sala atual:** o jogo não dá posição dentro da masmorra, mas dá o nome da sala. O painel mostra "Você está em: …", a planta troca de andar sozinha e destaca a sala.
- **Planta sem outro addon:** sem ForeverDungeonJournal, FojjiCore ou MapUtils, a planta usa as imagens do minimapa do próprio cliente.
- **Suas rotas:** no botão **Rotas** da planta, crie uma rota a partir da run (salas e chefes mortos), edite (caminho, caminho lateral, paradas, notas, desfazer), renomeie, exclua, exporte e importe no formato `!FDR1!` do ForeverDungeonRoutes.
- **Compartilhar:** envie a rota ao grupo ou à guilda (sempre com pergunta a quem recebe) ou a ordem dos chefes no chat. Funciona entre Carbonite e ForeverDungeonRoutes.
- Os dados vêm do ForeverDungeonRoutes, de Checkov23 (MIT), no addon interno **Carbonite.Dungeons**, carregado só dentro de masmorras. O ForeverDungeonRoutes não precisa estar instalado.

### Conhecido
- Ainda não testado no jogo. Nas masmorras clássicas com arte do MapUtils, o alinhamento da rota com a arte não foi conferido.

## v1.4.3

### Correções
- **Quests de masmorra:** clicar no monitor numa quest cujo objetivo fica dentro de uma masmorra traça a rota até a entrada da masmorra. Antes, nada era traçado. Dentro da masmorra, sem posição para o objetivo, o mapa fica como está.

### Conhecido
- Ainda não testado no jogo.

## v1.4.2

### Correções
- **Plantas das masmorras novas:** dentro da The Drowned City, Krol'dok Stronghold, Alcaz Prison e The Shaper's Terrace, a planta e o painel de chefes abrem sozinhos, sem precisar escolher a masmorra no menu.
- **Alcaz Prison com os dois andares:** Main Unit e Maximum Security Unit.

### Conhecido
- Ainda não testado no jogo. Sem o ForeverDungeonJournal, The Shaper's Terrace e o segundo andar da The Drowned City continuam sem chefes, e a Blackmaw Hold sem planta: nenhuma fonte tem esses dados.

## v1.4.1

### Correções
- **Rota até Mount Hyjal e Shen'dralas:** as duas zonas passam a ter ligação a pé com as vizinhas (Felwood e Winterspring; Mulgore, Desolace e Feralas), e a rota consegue chegar lá.
- **Barco para Southshore:** o The Bravery, que agora passa por Southshore entre Menethil e Auberdine, entra na rota da Aliança.
- **Portal de Dalaran:** a chegada em Stormwind fica no lugar certo.

### Conhecido
- As passagens a pé para Hyjal e Shen'dralas são provisórias: vêm do meio de cada borda de zona, não de uma passagem conferida, e podem cruzar uma montanha. Ainda não foram testadas no jogo, nem o barco para Southshore.

## v1.4.0

### Novidades
- **Mapa mais fluido:** arrastar e dar zoom no mapa acompanha o mouse quadro a quadro (até 60 por segundo), e o zoom desacelera suavemente no fim. Parado ou seguindo o personagem, o mapa continua na taxa de atualização das opções, sem custo extra. O botão de zoom da barra dá um passo, igual à roda do mouse.
- **Barra do mapa com ícones que dizem o que fazem:** zoom com lupa de + e −, Guia com lupa, Combate com as espadas de combate e Eventos com relógio, quando o jogo tem esses ícones; senão, ficam os de antes. O botão 3D aparece sempre, e os botões de outros addons adotados pela barra não somem mais quando ela é refeita.

### Correções
- **Zonas novas com nível:** Mount Hyjal (60), Shen'dralas e Riverglades (35-45) mostram a faixa de nível, e Zephras Isle passa a 1-12.
- **Voos novos:** Rog'mar (Riverglades, Horda), Summit of Eternity e Tainted Foothills (Mount Hyjal) entram no Guia e na rota.
- **Entradas das masmorras novas:** City of Dalaran, Ruins of Lordaeron, Excavation Site, The Hall of Thanes, Alcaz Prison, The Shaper's Terrace, The Drowned City e Blackmaw Hold apontam para a porta de verdade. Dalaran ganha a entrada de Silverpine e Ruins of Lordaeron a de Tirisfal.
- **Pedras de encontro:** The Drowned City e Excavation Site aparecem no Guia.

### Conhecido
- Os voos e as entradas novas vêm do MapUtils, do ForeverDungeonJournal e do Shortest Path Forever e ainda não foram conferidos no jogo. A entrada do The Hall of Thanes é provisória: as fontes divergem.
- O mapa mais fluido e os ícones novos da barra ainda não foram testados no jogo.
- Os ícones do mapa ainda são todos refeitos a cada atualização; redesenhar só o que mudou fica para uma próxima versão.

## v1.3.1

### Correções
- **Tooltip de missão preso na tela:** o quadro com as linhas de missão ("Missão: ...") que aparece ao passar o mouse em NPCs, itens e objetos fecha quando o mouse sai, em vez de ficar parado na tela.
- **Seta e pontos do minimapa no meio da tela:** fechar o mapa durante o combate não deixa mais a seta do personagem e os pontos do minimapa (minérios, missões) soltos na tela. Eles voltam quando o combate acaba ou quando o mapa é reaberto.

### Conhecido
- As duas correções passaram nos testes automatizados, mas ainda não foram testadas no jogo. Se depois de fechar o mapa em combate ainda sobrar alguma seta, abra uma issue com um print.

## v1.3.0

### Novidades
- **Distância em metros:** com o jogo em português, a seta, o mapa, o Guia, a lista de destinos e o monitor de quests mostram a distância em metros ("319 m") e, a partir de 1000, em quilômetros ("1,3 km"). Uma jarda conta como um metro, como no alcance das magias do jogo. Para escolher, use "Unidade de distância" em Opções > Rastreamento (Automática, Jardas ou Metros).
- **Ícones do mapa sem a moldura antiga:** correio, estalagem, banco, leiloeiro, mestre de voo e mestre de estábulo usam os ícones atuais da Blizzard quando o jogo os tem; os outros pontos do Guia (treinadores, nós de coleta) aparecem sem a moldura chanfrada, com o desenho inteiro. Para voltar ao visual antigo, ligue "Ícones clássicos" em Opções do Mapa.
- **Escolha dos ícones no assistente:** uma página nova pergunta quais ícones usar no mapa: os atuais da Blizzard, os clássicos ou, com o HandyNotes e o HandyNotes: MapNotes instalados, os do MapNotes. Com o MapNotes, os treinadores e os serviços do Guia ficam só com os ícones dele no mapa, sem duplicar; a lista do Guia continua guiando até eles.

### Correções
- **Seta ao fechar o RestedXP ou o Zygor:** fechar o guia tira o destino dele do Carbonite, e a seta some se não houver outro. Os seus destinos ficam; reabrir o guia devolve o destino do passo.
- **Ícone do jogador no mapa:** com o minimapa dentro do mapa, a seta do personagem não fica mais escondida embaixo das setas de rota e dos ícones.
- **Ícones do Guia:** as entradas de masmorra, os portais e os NPCs do Guia recebem o caminho completo do ícone. Antes, alguns podiam ficar sem imagem, e uma pasta do Guia sem ícone dava erro Lua.
- **Conexões das zonas novas:** os mapas do Forever com número acima de 2999 também entram no cálculo de rota entre zonas.

### Conhecido
- A distância em metros, os ícones novos, a página do assistente com o MapNotes e o ícone do jogador foram testados no jogo. A correção da seta do RestedXP e do Zygor e a das conexões das zonas novas ainda não foram.
- Uma quest que o guia colocou em destaque no rastreador do jogo continua sendo seguida depois de fechar o guia.
- Clicar num ícone do MapNotes no mapa não cria destino; para ser guiado, use a lista do Guia.

## v1.2.1

### Correções
- **Botão do Carbonite preso ao jogador:** com um coletor de botões (como o MinimapButtonButton), sair de uma masmorra não faz mais o botão do Carbonite aparecer no mapa seguindo o personagem.

### Conhecido
- Esta correção passou nos testes automatizados, mas ainda não foi testada no jogo. Se o botão continuar preso ao personagem, abra uma issue dizendo quando ele apareceu.

## v1.2.0

### Novidades
- **Sem seta dourada no mapa:** com o minimapa no mapa do Carbonite, a seta de quest do jogo some e a rota continua. O marcador 3D e o destaque dessa quest no jogo somem junto; para ter tudo de volta, desligue "Esconder seta de quest" em Opções do Minimapa.
- **Quem guia você até o destino:** escolha entre a seta do Carbonite, a do TomTom ou o Shortest Path Forever, no assistente de configuração ou em Opções > Rastreamento (exige recarregar a interface). Com o TomTom, o destino atual do Carbonite vira um waypoint dele. Com o Shortest Path Forever, ele planeja a rota mais rápida (voos, barcos, portais, pedra de regresso) e guia com a própria seta e linha. Só aparecem os addons instalados.
- **Caminho a pé pelo Shortest Path Forever:** com ele instalado, a linha de rota do Carbonite segue o caminho a pé dele (túneis e níveis das cidades), mesmo sem o GatherLite.
- **Assistente de configuração a cada versão:** abre de novo quando o addon é atualizado; o Novidades espera ele fechar.

### Correções
- **Zoom com rota:** o zoom que você escolhe fica até a rota acabar, e o mapa continua seguindo o personagem. Para voltar ao ajuste automático antes disso, clique no botão de zoom automático no mapa grande.
- Com o Shortest Path Forever instalado, o Carbonite não confunde mais o TomTom que ele cria com o TomTom de verdade.
- A opção "Ativar emulação do TomTom" passa a valer de fato.

### Conhecido
- TomTom e Shortest Path Forever como guia ainda não foram testados no jogo. Se com um deles a seta dourada voltar ou o marcador dele sumir, desligue "Esconder seta de quest" em Opções do Minimapa.

## v1.1.0

### Novidades
- **Usar só o minimapa da Blizzard:** opção nova em Opções do Minimapa. Esconde o mapa pequeno do Carbonite; M e o botão do minimapa abrem o mapa grande, e fechá-lo esconde o Carbonite de novo.
- **Monitor de missões redimensionável:** no tamanho fixo, arraste a borda esquerda ou direita para mudar a largura (fica salva); "Largura padrão" no menu do monitor volta ao padrão.

### Correções
- **Pontos de coleta no minimapa integrado:** com Localizar Plantas ou Minérios ativo, os pontos das ervas e minérios aparecem sobre o mapa do Carbonite, maiores e sem o terreno do minimapa. Três opções novas em Opções do Minimapa ajustam o comportamento.
- Monitor de missões: títulos e objetivos longos quebram em linhas em vez de alargar o card.
- Fechar o mapa grande com Esc durante o combate não gera mais erro.
- Com um coletor de botões (como o MinimapButtonButton), o botão do Carbonite não aparece mais solto ao lado do minimapa.
- README: o QuestieDB passa a ser obrigatório.

## v1.0.1

### Visual
- Novo logo da edição Forever no botão do minimapa (na coluna própria do Carbonite e nos coletores de botões), no brilho de novidade e na lista de addons.

## v1.0.0

Primeira versão com a numeração própria da edição. Base: Carbonite All in One v12.1.0-00023, de IrcDirk.

### Tema Blizzard (agora o padrão)
- Janelas com a moldura metálica do jogo, faixa de título e faixa de ferramentas; o minimapa integrado usa a versão compacta.
- Fonte original do jogo (Friz Quadrata) em todo o addon, inclusive no Monitor de missões.
- Menus e pop-ups com a moldura e a fonte do tooltip do jogo.
- Barra de rolagem fina do jogo em todas as listas e textos, e abas com o brilho dourado de botão selecionado.
- Diário de missões no layout do diário original, com o pergaminho nos detalhes.
- Monitor de missões alinhado; minimizar só esconde as missões, sem encolher a janela.
- Opções dentro do painel de configurações do jogo e botão do Carbonite pelo LibDBIcon, aceito pelos coletores de botões.

### Novidades
- **Rota até o lugar indicado pelo guarda:** o Carbonite marca no mapa o NPC que o guarda da cidade indica e traça a rota até ele.
- **Planta da masmorra com M:** rota pelos chefes, retratos, minimapa ao vivo e as quests do registro para aquela masmorra.
- **Jornada do personagem:** níveis, quests, zonas, mortes e masmorras de cada personagem (`/carb jornada`).
- **Fila de destinos:** vários destinos em sequência e a janela Destinos para ordenar, ir agora, remover e inverter (`/carb destinos`).
- **Rotas mais espertas:** começo pela pedra de regresso ou por teleporte de mago (desligado por padrão) e rota a pé contornando o terreno com o GatherLite.
- **Navios, zepelins e bonde** em movimento no mapa, com o horário no píer.
- Assistente de primeira execução e modo básico de opções.
- Aviso no jogo quando sair uma versão nova da edição.
- Pedras de encontro no Guia e curandeiro espiritual mais próximo destacado.

### Correções
- Minimapa integrado: a máscara redonda antiga não existe no cliente e deixava o minimapa nativo sem desenhar nada.
- Transparência do minimapa acoplado aplicada de verdade.
- Mapa grande abre na zona do jogador e mantém o desenho em `/carb map show`, `hide` e `toggle`.
- Diário de quests: rolagem até as recompensas, objetivos sem repetição e XP lida do cliente e do Questie.
- Janelas de informação atualizadas periodicamente e com dica quando vazias.
- Muitos textos traduzidos para o português, com datas, duração e moeda no formato do cliente.

### Conhecido
- Os pontos de coleta (Localizar Ervas e Minérios) ainda não aparecem por cima do mapa no minimapa integrado; no modo acoplado aparecem ([#214](https://github.com/Alexsir-Wolf/Carbonite-Forever/issues/214)).

## v12.1.0-00023-forever.1

Base: Carbonite All in One v12.1.0-00023, de IrcDirk.

### Novidades
- **Quests do Forever a partir do QuestieDB:** com o QuestieDB ativo, o Carbonite passa a mostrar quem dá, onde entregar e os objetivos das cerca de 1.300 quests do Forever que não estavam na base dele. As quests que ele já tinha não mudam.
- **Narração do Spoken na lista de quests:** botão ▶ ao lado do ícone das quests que o Spoken narra.
- **Minimapa ao vivo em masmorras:** a janela do mapa mostra o minimapa da Blizzard com o nome da masmorra, em vez de um mapa em branco ou errado.

### Distribuição
- Os `.toc` não trazem mais os ids da CurseForge e do WoWInterface. Assim, os gerenciadores de addons não trocam a edição pela versão oficial.
- As releases são publicadas a partir das tags `v*-forever*`.
