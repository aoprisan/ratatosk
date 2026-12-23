///|
async fn main {
  let app = @moonback.App(ctx => {
    @server.mount(ctx, "/", @app.program(), title="ratatosk counter")
    // For example /hello/Odin?count=5
    @server.mount(ctx, "/hello/:name", @app.program(), title="ratatosk counter")
  })
  defer app.close()
  println("http://127.0.0.1:3000/")
  app.serve(@moonback.listen(host="127.0.0.1", port=3000))
}
