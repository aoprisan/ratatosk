///|
async fn main {
  let app = @moonback.App(ctx => {
    @server.mount(ctx, "/", @app.program(), title="ratatosk pages")
    @server.mount(ctx, "/item/:id", @app.program(), title="ratatosk pages")
  })
  defer app.close()
  println("http://127.0.0.1:3000/")
  app.serve(@moonback.listen(host="127.0.0.1", port=3000))
}
