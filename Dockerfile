# 部屋のサーバー(公開用・Render の無料の Web Service)。docs/設計図/公開.md
# 中身:Linux の Godot 4.7.2(画面なしで動かす)+ サーバーに要る 3 つのフォルダ(net・rules・server)だけ。
# 絵・音・画面のコードは入れない(小さく・早く起きる)。ポートは環境変数 PORT(Render が入れる。無ければ 10000)。
# 手もとで:docker build -t lantern-thread . && docker run --rm -e PORT=10000 -p 18920:10000 lantern-thread
FROM python:3.12-slim AS get
ARG GV=4.7.2
# 取ってくる所(ふだんは Godot の公式。手もとの試しでは、すでにある zip を渡せる:--build-arg GODOT_ZIP_URL=http://…)
ARG GODOT_ZIP_URL=https://github.com/godotengine/godot/releases/download/${GV}-stable/Godot_v${GV}-stable_linux.x86_64.zip
RUN python3 -c "import urllib.request, zipfile, os; urllib.request.urlretrieve(os.environ['GODOT_ZIP_URL'], '/tmp/g.zip'); zipfile.ZipFile('/tmp/g.zip').extractall('/tmp')" \
 && mv /tmp/Godot_v${GV}-stable_linux.x86_64 /godot && chmod +x /godot && rm /tmp/g.zip

FROM debian:bookworm-slim
RUN useradd -m -u 1000 game
COPY --from=get /godot /usr/local/bin/godot
WORKDIR /srv
# サーバーだけの小さなプロジェクト(project.godot は autoload なし。ルールのコードは画面と同じ物)
RUN printf 'config_version=5\n\n[application]\n\nconfig/name="lantern-thread-server"\n' > project.godot
COPY game/net ./net
COPY game/rules ./rules
COPY game/server ./server
RUN chown -R game /srv
USER game
ENV PORT=10000 HOME=/home/game
EXPOSE 10000
CMD ["godot", "--headless", "--path", "/srv", "-s", "res://server/server_main.gd"]
