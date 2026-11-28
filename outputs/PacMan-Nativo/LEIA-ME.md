# PAC-MAN nativo para Mac

Abra **Pac-Man.app** com dois cliques. O jogo é um aplicativo nativo Swift/SpriteKit para este Mac Apple Silicon, compatível com macOS 13 ou posterior. Não usa navegador, servidor ou internet, nem exige Python ou Node. Você pode mover o aplicativo para a pasta Aplicativos quando quiser.

## Controle

Conecte o DualShock 4 ou DualSense ao Mac por USB ou Bluetooth. O rodapé passa de TECLADO para DUALSHOCK 4 ou DUALSENSE quando o macOS disponibilizar o controle ao jogo.

- Direcional ou analógico esquerdo: movimentar.
- ✕: iniciar ou continuar uma partida pausada.
- Options/Menu: pausar ou continuar.
- Setas ou WASD: alternativa pelo teclado.
- Enter: iniciar/continuar. P ou espaço: pausa. F: tela cheia. M: som. C: diagnóstico do controle.
- Command+N: nova partida. Command+Q: sair.

O direcional tem prioridade sobre o analógico. Há zona morta de 25% no analógico. A última curva solicitada fica armazenada até uma passagem válida; soltar o direcional não interrompe o movimento, seguindo o comportamento do arcade. É possível inverter o movimento entre casas. O jogo pausa ao desconectar o controle; sem controle conectado, também pausa ao perder o foco. Clique na janela para devolver o foco ao jogo.

## Mecânicas

Labirinto clássico 28×31, 240 pastilhas e quatro energizadores; quatro padrões de perseguição; dispersão e perseguição alternadas; túneis; fantasmas vulneráveis e olhos retornando à casa; bônus por frutas; 3 vidas; uma vida extra aos 10.000; fases com velocidades e duração de energizadores variáveis. Pontos: 10 por pastilha, 50 por energizador, 200/400/800/1600 por fantasmas e 100 a 5000 por bônus. Recorde e preferência de som salvos localmente nas preferências do aplicativo.

Esta é uma recriação independente, não emulação da ROM. O timing, a liberação de fantasmas e colisões são aproximados. Os intervalos e sons são próprios; não reproduz as três animações originais quadro a quadro nem a falha da fase 256. Gráficos vetoriais em resolução Retina, mantendo a proporção do labirinto em tela cheia.

## Verificação

17 testes nativos cobrem o mapa e a acessibilidade das pastilhas, leitura dos eixos, zona morta, mudanças consecutivas de direção, curva antecipada, pausa, túneis, energizadores, retorno dos fantasmas, vidas, frutas, fim de jogo, progressão e simulação prolongada. A janela nativa foi aberta e testada com teclado. A verificação posterior reconheceu o DualShock 4 por Bluetooth; a interface registrou comandos físicos para esquerda e cima e a partida avançou de 70 para 2510 pontos.

Código-fonte em `Fonte/`. Para recompilar, execute `./Compilar.command`; isso requer as ferramentas de desenvolvimento Apple. O aplicativo pronto não requer essas ferramentas.

Referência das mecânicas: [The Pac-Man Dossier](https://phil.rodgers.ai/pacmandossier/). Implementação nativa com os frameworks Apple incluídos no macOS.

## Diagnóstico da versão 1.1

A partida agora aguarda uma direção antes da contagem inicial. A tela `C` mostra quantos controles o GameController reconhece, nome, eixos, eventos e botões em tempo real. Foram adicionados o perfil ExtendedGamepad ao pacote, redetecção periódica, captura de eventos e leitura de snapshots. A leitura de controle permanece ativa quando a janela perde foco.

Na verificação inicial, GameController retornou zero controles. Na verificação posterior, os Ajustes do macOS mostraram DUALSHOCK 4 Wireless Controller conectado por Bluetooth, e o jogo reconheceu esse dispositivo com 83 eventos recebidos. A partida depois avançou de 70 para 2510 pontos, com comandos de esquerda e cima observados no rodapé. Os demais botões e direções ainda dependem da confirmação do jogador.

## Versão 1.2.0 — ritmo gradual

Executável recompilado em 27/11/2026. Na fase 1, Pac-Man começa 20% mais lento e os fantasmas aproximadamente 25% mais lentos em comparação à versão 1.1. A velocidade cresce em pequenos passos por fase, com limite. Há pausa de 1/60 s ao comer uma pastilha e 3/60 s ao comer um energizador; os fantasmas continuam se movendo nessas pausas. Essa curva mais acessível é uma adaptação, não a tabela exata da ROM original. A versão aparece no título da janela.
