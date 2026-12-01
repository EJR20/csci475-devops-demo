package demo;
import org.junit.Test;

import static org.junit.Assert.assertTrue;

public class AppTest {
    @Test
    public void pageIdentifiesApplication() {
        assertTrue(App.page().contains("CSCI 475"));
    }

    @Test
    public void pageReportsRunning() {
        assertTrue(App.page().contains("Application is running."));
    }
}
