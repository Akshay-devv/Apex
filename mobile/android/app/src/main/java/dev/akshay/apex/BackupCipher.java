package dev.akshay.apex;

import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.SecureRandom;
import java.util.Arrays;
import javax.crypto.Cipher;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.PBEKeySpec;
import javax.crypto.spec.SecretKeySpec;

/** Versioned authenticated local backup. Does not use a device-bound key. */
public final class BackupCipher {
    private static final byte[] MAGIC = "APEXBK01".getBytes(StandardCharsets.US_ASCII);
    private static final int SALT = 16, NONCE = 12, TAG = 16;
    private static final int HEADER = MAGIC.length + SALT + NONCE;
    public static final int MAX_PLAINTEXT = 16 * 1024 * 1024;
    public static final int MAX_FILE = MAX_PLAINTEXT + HEADER + TAG;
    private static final int ITERATIONS = 600_000;

    private BackupCipher() {}

    private static Cipher cipher(int mode, char[] password, byte[] header)
            throws GeneralSecurityException {
        byte[] salt = Arrays.copyOfRange(header, MAGIC.length, MAGIC.length + SALT);
        byte[] nonce = Arrays.copyOfRange(header, MAGIC.length + SALT, HEADER);
        PBEKeySpec spec = new PBEKeySpec(password, salt, ITERATIONS, 256);
        byte[] key = null;
        try {
            key = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).getEncoded();
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(mode, new SecretKeySpec(key, "AES"), new GCMParameterSpec(TAG * 8, nonce));
            cipher.updateAAD(header);
            return cipher;
        } finally {
            spec.clearPassword();
            if (key != null) Arrays.fill(key, (byte) 0);
        }
    }

    public static byte[] encrypt(byte[] plaintext, char[] password)
            throws GeneralSecurityException {
        if (plaintext.length == 0 || plaintext.length > MAX_PLAINTEXT || password.length < 12)
            throw new GeneralSecurityException("Invalid backup size or password");
        byte[] header = new byte[HEADER];
        new SecureRandom().nextBytes(header);
        System.arraycopy(MAGIC, 0, header, 0, MAGIC.length);
        byte[] encrypted = cipher(Cipher.ENCRYPT_MODE, password, header).doFinal(plaintext);
        byte[] out = Arrays.copyOf(header, HEADER + encrypted.length);
        System.arraycopy(encrypted, 0, out, HEADER, encrypted.length);
        return out;
    }

    public static byte[] decrypt(byte[] file, char[] password)
            throws GeneralSecurityException {
        if (file.length <= HEADER + TAG || file.length > MAX_FILE || password.length < 12
                || !Arrays.equals(MAGIC, Arrays.copyOf(file, MAGIC.length)))
            throw new GeneralSecurityException("Unsupported or invalid backup");
        byte[] header = Arrays.copyOf(file, HEADER);
        return cipher(Cipher.DECRYPT_MODE, password, header)
            .doFinal(file, HEADER, file.length - HEADER);
    }
}
