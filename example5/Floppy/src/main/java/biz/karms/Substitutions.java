package biz.karms;

import com.oracle.svm.common.option.CommonOptionParser;
import com.oracle.svm.common.option.UnsupportedOptionClassException;
import com.oracle.svm.core.annotate.Delete;
import com.oracle.svm.core.annotate.Substitute;
import com.oracle.svm.core.annotate.TargetClass;
import jdk.graal.compiler.options.OptionDescriptor;
import jdk.graal.compiler.options.OptionKey;
import org.graalvm.collections.EconomicMap;

import java.io.PrintStream;
import java.nio.charset.Charset;
import java.util.Locale;
import java.util.Spliterator;
import java.util.concurrent.ForkJoinPool;
import java.util.function.Predicate;
import java.util.stream.Stream;

public class Substitutions {
    @TargetClass(java.lang.System.class)
    static final class Target_java_lang_System {

        @Substitute
        private static void setJavaLangAccess() {
            System.out.println("Nothing.");
        }

    }

    @TargetClass(java.util.regex.Pattern.class)
    @Delete
    static final class Target_java_util_regex_Pattern {

    }

    @TargetClass(java.lang.String.class)
    static final class Target_java_lang_String {
        @Substitute
        public static String format(Locale l, String format, Object... args) {
            return null;
        }

        @Substitute
        public static String format(String format, Object... args) {
            return null;
        }

        //4918264
        @Substitute
        public String toLowerCase() {
            return null;
        }

        @Substitute
        public String toLowerCase(Locale locale) {
            return null;
        }

        //4180984
        @Substitute
        private static byte[] encode(Charset cs, byte coder, byte[] val) {
            return val;
        }
        //4164600
    }

    //4197368   25 needs this...
    //@TargetClass(className = "java.lang.CharacterData")
    //@Delete
    //static final class Target_java_lang_CharacterData {
    //}
    //4180984

    @TargetClass(java.util.stream.StreamSupport.class)
    static final class Target_java_util_stream_StreamSupport {
        @Substitute
        public static <T> Stream<T> stream(Spliterator<T> spliterator, boolean parallel) {
            return null;
        }
    }
    //4860920

    @TargetClass(java.util.concurrent.ForkJoinPool.class)
    static final class Target_java_util_concurrent_ForkJoinPool {
        @Substitute
        public static ForkJoinPool commonPool() {
            return null;
        }
    }
    //4852728

    @TargetClass(java.util.concurrent.CopyOnWriteArrayList.class)
    static final class Target_java_util_concurrent_CopyOnWriteArrayList {
        @Substitute
        public Object clone() {
            return null;
        }
    }

    //4295672

    @TargetClass(com.oracle.svm.common.option.CommonOptionParser.class)
    static final class Target_com_oracle_svm_common_option_CommonOptionParser {
        @Substitute
        public static CommonOptionParser.OptionParseResult parseOption(
                EconomicMap<String, OptionDescriptor> options, Predicate<OptionKey<?>> isHosted, String option,
                EconomicMap<OptionKey<?>, Object> valuesMap,
                String optionPrefix, CommonOptionParser.BooleanOptionFormat booleanOptionFormat) throws
                UnsupportedOptionClassException {
            return null;
        }

        //4217848
        @Substitute
        public static void printFlags(Predicate<OptionDescriptor> filter, EconomicMap<String, OptionDescriptor> options,
                String prefix, PrintStream out, boolean verbose) {

        }
    }

    //5569528
    @TargetClass(java.lang.reflect.Method.class)
    static final class Target_java_lang_reflect_Method {
        @Substitute
        public Object invoke(Object obj, Object... args) {
            return null;
        }
    }

}
