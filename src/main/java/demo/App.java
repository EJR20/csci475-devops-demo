package demo;
import com.sun.net.httpserver.HttpServer;
import com.sun.net.httpserver.HttpExchange;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.io.IOException;
public class App {
 public static String page() { return "<!doctype html><html lang='en'><meta charset='utf-8'><title>DevOps Demo</title><body style='font:20px system-ui;max-width:720px;margin:80px auto'><h1>CSCI 475 | DevOps Demo</h1><p>Java web application</p><p>Application is running.</p><p>Jenkins · Maven · Docker · Kubernetes</p></body></html>"; }
 static void reply(HttpExchange e, String type, String body) throws IOException {
  byte[] bytes=body.getBytes(StandardCharsets.UTF_8); e.getResponseHeaders().set("Content-Type",type); e.sendResponseHeaders(200,bytes.length); try(var out=e.getResponseBody()){out.write(bytes);} System.out.println(e.getRequestMethod()+" "+e.getRequestURI());
 }
 public static void main(String[] args) throws IOException {
  var server=HttpServer.create(new InetSocketAddress(Integer.getInteger("port",8080)),0);
  server.createContext("/health",e->reply(e,"text/plain; charset=utf-8","OK"));
  server.createContext("/",e->reply(e,"text/html; charset=utf-8",page())); server.start(); System.out.println("Listening on port " + server.getAddress().getPort());
 }
}
