import dev.akshay.apex.BackupCipher;
import java.util.Arrays;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;

public final class BackupCipherCheck {
    public static void main(String[] args) throws Exception {
        byte[] data = "APEX synthetic backup test".getBytes(StandardCharsets.UTF_8);
        char[] password = "test-only-password".toCharArray();
        byte[] first = BackupCipher.encrypt(data, password);
        byte[] second = BackupCipher.encrypt(data, password);
        if (Arrays.equals(first, second) || !Arrays.equals(data, BackupCipher.decrypt(first, password)))
            throw new AssertionError("Roundtrip or nonce randomization failed");
        try {
            BackupCipher.decrypt(first, "wrong-test-password".toCharArray());
            throw new AssertionError("Wrong password accepted");
        } catch (GeneralSecurityException expected) {}
        first[first.length - 1] ^= 1;
        try {
            BackupCipher.decrypt(first, password);
            throw new AssertionError("Tampered backup accepted");
        } catch (GeneralSecurityException expected) {}
        try {
            BackupCipher.decrypt(new byte[0], password);
            throw new AssertionError("Invalid backup accepted");
        } catch (GeneralSecurityException expected) {}
        System.out.println("Backup cipher test passed: authenticated roundtrip, random salt/nonce, wrong password, and tampering.");
    }
}
